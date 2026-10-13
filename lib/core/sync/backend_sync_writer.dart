// T-301 Slice 1 — backend write adapter (D301-B1..B5).
//
// Replaces only the TRANSPORT of a queued mutation: instead of writing
// Firestore directly, it POSTs the locked write envelope to the Worker,
// which owns the authoritative `updatedAt`. The queue state machine,
// payload reconstruction, triggers, and UID-at-write protection are
// untouched (Slice 2 owns wiring this into the processor).
//
// Security: the Firebase ID token lives in memory only (SDK-owned), is
// sent as a Bearer header, and never enters logs, exceptions, Drift, or
// the queue. Redirects are disabled so a compromised DNS cannot siphon
// the token to an arbitrary host.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../database/app_database.dart';
import 'sync_failure.dart';
import 'sync_idempotency.dart';

/// Provides the current Firebase ID token. `null` = no session.
/// Implemented by `AuthRepository.getIdToken` (tear-off compatible).
typedef TokenProvider = Future<String?> Function({bool forceRefresh});

/// Injectable transport seam. Receives a fully-built POST with redirects
/// disabled; returns the raw response. Tests inject fakes here.
typedef HttpPoster = Future<http.Response> Function(http.BaseRequest request);

/// Placeholder T-301 Worker endpoint (cutover activates it).
///
/// No production Worker is deployed yet: until deployment, pushes through
/// this endpoint fail transport-level and rows stay pending by design —
/// local-first reads are unaffected and the backlog drains on cutover.
/// Replaced with the real URL by the deployment step, never by editing
/// call sites (the endpoint flows through [BackendConfig] only).
const t301SyncEndpoint = 'https://t301-sync-boundary.sanmithvishesh22.workers.dev/sync/write';

/// Minimum endpoint configuration. No production URL lives here: the
/// wiring slice supplies it (see BackendConfig.local for tests).
class BackendConfig {
  const BackendConfig({
    required this.endpoint,
    this.timeout = const Duration(seconds: 10),
    this.maxBodyBytes = 65536,
  });

  /// Same 10-second deadline as the direct Firestore writer
  /// (`firestore_sync_writer.dart`), so backend unreachability degrades
  /// identically to Firestore unreachability today.
  final Uri endpoint;
  final Duration timeout;
  final int maxBodyBytes;
}

/// Canonical success: the backend-accepted write and its authoritative
/// timestamp. Returned timestamps are server-generated; a response that
/// lacks one is a protocol failure, never a success.
class BackendWriteOutcome {
  const BackendWriteOutcome({
    required this.authoritativeUpdatedAt,
    required this.duplicate,
  });

  final DateTime authoritativeUpdatedAt;
  final bool duplicate;
}

class BackendSyncWriter {
  BackendSyncWriter({
    required this.config,
    required this.tokenProvider,
    HttpPoster? poster,
  }) : _poster = poster ?? _defaultPoster;

  final BackendConfig config;
  final TokenProvider tokenProvider;
  final HttpPoster _poster;

  static Future<http.Response> _defaultPoster(http.BaseRequest request) async {
    // A fresh client per call: no shared lifecycle to leak across drains.
    // The caller applies config.timeout around this future; no inner
    // deadline so there is exactly one timeout owner.
    final client = http.Client();
    try {
      final streamed = await client.send(request);
      final body = await streamed.stream.toBytes();
      return http.Response.bytes(
        body,
        streamed.statusCode,
        headers: streamed.headers,
      );
    } finally {
      client.close();
    }
  }

  /// Writes one queued mutation through the backend.
  ///
  /// [entry] supplies the locked envelope identity; [path] and [payload]
  /// are the processor-rebuilt Firestore destination and document fields
  /// (unchanged construction). `idempotencyKey` is the stable operation
  /// identity from [idempotencyKeyFor] (owner + entity/operation type +
  /// stable entity UUID, plus a payload fingerprint for rider_metrics) —
  /// never the SQLite row id, which is reused after reinstall and collides
  /// across installations (see sync_idempotency.dart).
  ///
  /// Throws [SyncFailure]: terminal (permissionDenied/invalidArgument)
  /// stops the row; anything else stays pending. Never throws the token.
  Future<BackendWriteOutcome> writeEntry({
    required SyncQueueEntryRow entry,
    required String path,
    required Map<String, dynamic> payload,
  }) async {
    final token = await _tokenOrThrow();
    final built = _buildRequest(entry, path, payload, token);
    http.Response response = await _post(built.request);

    if (response.statusCode == 401) {
      // One forced refresh, one retry, then terminal. Never a loop.
      final refreshed = await _tokenOrThrow(forceRefresh: true);
      final retry = _buildRequest(entry, path, payload, refreshed);
      response = await _post(retry.request);
      if (response.statusCode == 401) {
        throw const SyncFailure(
          SyncFailureCode.permissionDenied,
          detail: 'backend rejected refreshed session',
        );
      }
      return _handleResponse(entry, response, sentKey: retry.key);
    }
    return _handleResponse(entry, response, sentKey: built.key);
  }

  Future<String> _tokenOrThrow({bool forceRefresh = false}) async {
    final token = await tokenProvider(forceRefresh: forceRefresh);
    if (token == null || token.isEmpty) {
      // No session: terminal, like permission-denied halting the drain.
      // The token value (absent) cannot leak because there is none.
      throw const SyncFailure(
        SyncFailureCode.permissionDenied,
        detail: 'no Firebase session for backend write',
      );
    }
    return token;
  }

  /// A built POST plus the stable idempotency key it carries, so the
  /// response validator can confirm the reply refers to this exact attempt.
  _BuiltRequest _buildRequest(
    SyncQueueEntryRow entry,
    String path,
    Map<String, dynamic> payload,
    String token,
  ) {
    // parentPath comes straight from the queue row the processor built;
    // path is unused for routing (the HTTP destination is always the
    // fixed configured endpoint) and is kept in the signature so a
    // future SyncWriter-shaped wiring needs no signature change. The
    // backend re-derives and enforces ownership itself.
    //
    // rider_metrics carries a device-clock `updatedAt` in its rebuilt
    // payload (required by the direct-write rules path), but the backend
    // denylist rejects client updatedAt (D301-B3) and stamps its own
    // server time instead — so it is stripped here, at the transport
    // boundary, and nowhere else. The shared _buildPayload is untouched
    // so the direct path keeps working until cutover.
    final outgoing = Map<String, dynamic>.from(payload);
    if (entry.entityType == 'rider_metrics') {
      outgoing.remove('updatedAt');
    }
    final jsonPayload = _jsonSafe(outgoing) as Map<String, dynamic>;
    final key = idempotencyKeyFor(
      ownerUid: entry.ownerUid,
      entityType: entry.entityType,
      entityId: entry.entityId,
      operation: entry.operation,
      payload: jsonPayload,
    );
    final body = jsonEncode({
      'entityType': entry.entityType,
      'entityId': entry.entityId,
      'parentPath': entry.parentPath,
      'operation': entry.operation,
      // Remaining DateTimes (none today besides the stripped field, but
      // defensively any) become ISO-8601 strings for JSON transport; the
      // backend converts allowlisted timestamp fields back to Firestore
      // timestamps. The authoritative timestamp still comes only from
      // the backend response, never from these fields.
      'payload': jsonPayload,
      'idempotencyKey': key,
    });
    final request = http.Request('POST', config.endpoint)
      ..headers['Content-Type'] = 'application/json'
      ..headers['Authorization'] = 'Bearer $token'
      ..body = body
      ..followRedirects = false
      ..maxRedirects = 0;
    return _BuiltRequest(request, key);
  }

  Future<http.Response> _post(http.BaseRequest request) async {
    try {
      return await _poster(request).timeout(config.timeout);
    } on TimeoutException {
      throw SyncFailure(
        SyncFailureCode.timeout,
        detail: 'backend write timed out',
      );
    } on SyncFailure {
      // A poster that already speaks the typed contract (tests, future
      // transports) passes through untouched — never downgraded to
      // unknown/retryable by the catch-all below.
      rethrow;
    } catch (e) {
      // Transport failures carry no token material (headers never enter
      // package:http exception messages); keep the project convention of
      // logging the raw error via detail.
      throw SyncFailure.fromUnclassified(_sanitized(e));
    }
  }

  /// Defense in depth: exception text must never contain the Bearer token,
  /// even if a transport ever echoes headers. RuntimeType-only shaping
  /// would lose the T-203 raw-log convention, so redact instead.
  Object _sanitized(Object e) => _RedactedError(e);

  /// Deep-converts a rebuilt payload to JSON-safe values. Only DateTime
  /// needs conversion today (all other payload values are JSON-native);
  /// anything else passes through untouched.
  ///
  /// DateTimes are always emitted as UTC (`Z`-suffixed): a local
  /// `toIso8601String()` carries no offset, and the worker parses ISO
  /// strings with `Date.parse`, which treats an offset-less string as UTC.
  /// That reinterpretation shifts the instant by the device offset (e.g.
  /// +5:30 for IST turns a 5 Oct 20:35 fill-up into 20:35 UTC, displayed
  /// as 6 Oct), so the calendar day must never cross the transport
  /// without its zone. Emitting UTC preserves the exact instant, and every
  /// display site renders `toLocal()` calendar components from it.
  Object? _jsonSafe(Object? value) {
    if (value is DateTime) return value.toUtc().toIso8601String();
    if (value is Map) {
      return {
        for (final e in value.entries) e.key.toString(): _jsonSafe(e.value),
      };
    }
    if (value is List) return value.map(_jsonSafe).toList();
    return value;
  }

  BackendWriteOutcome _handleResponse(
    SyncQueueEntryRow entry,
    http.Response response, {
    required String sentKey,
  }) {
    final status = response.statusCode;
    if (status == 400) {
      throw const SyncFailure(
        SyncFailureCode.invalidArgument,
        detail: 'backend rejected envelope',
      );
    }
    if (status == 403) {
      throw const SyncFailure(
        SyncFailureCode.permissionDenied,
        detail: 'backend denied write',
      );
    }
    if (status >= 300 && status < 400) {
      // Redirects disabled: a 3xx means endpoint misconfiguration.
      // Terminal so it surfaces instead of retrying forever.
      throw const SyncFailure(
        SyncFailureCode.invalidArgument,
        detail: 'backend redirected',
      );
    }
    if (status == 429 || status >= 500) {
      throw SyncFailure(
        SyncFailureCode.unavailable,
        detail: 'backend status $status',
      );
    }
    if (status != 200) {
      final parsed = _parseBody(response);
      final retryable =
          parsed is Map<String, dynamic> &&
          (parsed['error'] is Map<String, dynamic>) &&
          ((parsed['error'] as Map<String, dynamic>)['retryable'] == true);
      if (!retryable) {
        throw const SyncFailure(
          SyncFailureCode.invalidArgument,
          detail: 'backend error',
        );
      }
      throw SyncFailure(
        SyncFailureCode.unknown,
        detail: 'backend status $status',
      );
    }
    final parsed = _parseBody(response);
    if (parsed is! Map<String, dynamic> || parsed['success'] != true) {
      throw const SyncFailure(
        SyncFailureCode.invalidArgument,
        detail: 'malformed backend success',
      );
    }
    final updatedAt = parsed['updatedAt'];
    if (updatedAt is! String || updatedAt.isEmpty) {
      // Missing authoritative timestamp: the write cannot be treated as
      // successful locally. Terminal protocol failure, never silent accept.
      throw const SyncFailure(
        SyncFailureCode.invalidArgument,
        detail: 'backend success without authoritative updatedAt',
      );
    }
    if (parsed['idempotencyKey']?.toString() != sentKey) {
      throw const SyncFailure(
        SyncFailureCode.invalidArgument,
        detail: 'backend idempotencyKey mismatch',
      );
    }
    // Full operation-identity validation: the response must refer to the
    // exact logical operation being processed, not merely echo the key. A
    // replayed/conflicting/wrong-operation success must never acknowledge
    // this entry. Echo fields are required from the fixed Worker; a
    // pre-fix Worker omits them (backward compatible: key + timestamp
    // checks above still apply), in which case absence is accepted but any
    // present field must match.
    for (final field in ['entityType', 'entityId', 'operation']) {
      final echoed = parsed[field];
      if (echoed == null) continue;
      final expected = field == 'entityType'
          ? entry.entityType
          : field == 'entityId'
          ? entry.entityId
          : entry.operation;
      if (echoed.toString() != expected) {
        throw const SyncFailure(
          SyncFailureCode.invalidArgument,
          detail: 'backend operation identity mismatch',
        );
      }
    }
    late final DateTime stamped;
    try {
      stamped = DateTime.parse(updatedAt);
    } catch (_) {
      throw const SyncFailure(
        SyncFailureCode.invalidArgument,
        detail: 'backend updatedAt unparseable',
      );
    }
    return BackendWriteOutcome(
      authoritativeUpdatedAt: stamped,
      duplicate: parsed['duplicate'] == true,
    );
  }

  Object? _parseBody(http.Response response) {
    if (response.bodyBytes.length > config.maxBodyBytes) {
      throw const SyncFailure(
        SyncFailureCode.invalidArgument,
        detail: 'backend response over size limit',
      );
    }
    try {
      return jsonDecode(response.body);
    } catch (_) {
      throw const SyncFailure(
        SyncFailureCode.invalidArgument,
        detail: 'backend response not JSON',
      );
    }
  }
}

/// A built backend POST plus the stable idempotency key it carries.
class _BuiltRequest {
  const _BuiltRequest(this.request, this.key);
  final http.BaseRequest request;
  final String key;
}

/// Wraps a transport error so its [toString] cannot leak a Bearer token
/// even if a future http version echoes request headers in messages.
class _RedactedError implements Exception {
  _RedactedError(this.inner);
  final Object inner;

  @override
  String toString() {
    final raw = inner.toString();
    // Bearer material is base64url/JWT-shaped; strip anything resembling
    // an Authorization value while keeping the error class for the log.
    final scrubbed = raw.replaceAll(
      RegExp(r'Bearer\s+[A-Za-z0-9\-_=]+\.+[A-Za-z0-9\-_=+\/]*'),
      'Bearer [redacted]',
    );
    return '${inner.runtimeType}: $scrubbed';
  }
}
