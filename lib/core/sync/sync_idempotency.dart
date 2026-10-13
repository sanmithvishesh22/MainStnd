// Stable outbound idempotency identities (permanent-sync fix).
//
// The transport used to send the SQLite autoincrement queue-entry id as the
// backend idempotency key. Those ids are reused after a reinstall or database
// recreation, so an unrelated new operation could be mistaken for a replay of
// an old one, and the Worker (`syncOps/{key}`, unscoped) would return the old
// result without checking identity — the client then acknowledged an
// unrelated operation.
//
// Keys are now derived from the authenticated owner, the entity/operation
// type, and the stable entity UUID already stored on every queue entry, so:
//   - two devices, two UIDs, and separate installations cannot collide
//     (UUID v4 entity ids plus the owner prefix);
//   - a fresh database generates fresh entity UUIDs, hence fresh keys — the
//     bare-integer namespace of the old scheme is never reused;
//   - retries of the same queue row send the same key (idempotent).
//
// rider_metrics semantics (traced before changing keys): repositories
// coalesce metrics with delete-then-insert so at most one PENDING metrics
// entry exists per owner, and each generation carries NEW counter values that
// MUST reach the backend (a new count is a new logical operation, not a
// retry). Successive generations therefore share owner/type/entity/operation
// and would collide on an identity-only key, stranding new counts as
// conflicts. The metrics key additionally carries a fingerprint of the exact
// payload being sent: identical retries deduplicate (same key, verified
// replay), while a new counter state gets a new key and writes through.
// Same counters from two devices under one UID share a key, but the value is
// identical so echoing the winner's timestamp is harmless (no duplicate
// entity exists for metrics — one doc per rider).
//
// Legacy bare-integer keys (`^[0-9]+$`, the pre-fix scheme) are still
// accepted by the Worker on a deprecated path; new keys never look like
// integers, so the namespaces cannot collide.

/// True for keys minted by the pre-fix scheme (SQLite row ids).
bool isLegacyIntegerIdempotencyKey(String key) =>
    RegExp(r'^[0-9]+$').hasMatch(key);

/// Derives the backend idempotency key for one queued operation.
///
/// [payload] is the JSON-safe outgoing map (post-strip, e.g. metrics without
/// the denylisted device `updatedAt`). It is only consulted for
/// `rider_metrics`; every other entity type keys on identity alone because
/// its entity row is immutable after enqueue (no update path reuses an
/// entity id with a new payload today).
String idempotencyKeyFor({
  required String ownerUid,
  required String entityType,
  required String entityId,
  required String operation,
  Map<String, dynamic>? payload,
}) {
  final base = '$ownerUid:$entityType:$entityId:$operation';
  if (entityType != 'rider_metrics') return base;
  return '$base:${_payloadFingerprint(payload ?? const {})}';
}

/// Short deterministic fingerprint of a JSON-safe payload map.
///
/// Canonicalizes with sorted keys (recursively) so field order never affects
/// the key, then folds with FNV-1a 64. Pure Dart, no new dependency; only
/// needs self-consistency on this device (the Worker computes its own
/// server-side fingerprint for replay verification — the two never have to
/// match each other).
String _payloadFingerprint(Map<String, dynamic> payload) {
  final canonical = _canonicalJson(payload);
  var hash = 0xcbf29ce484222325;
  for (var i = 0; i < canonical.length; i++) {
    hash ^= canonical.codeUnitAt(i);
    hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
  }
  return hash.toRadixString(16).padLeft(16, '0');
}

/// Canonical JSON encoding with recursively sorted map keys.
///
/// Handles the JSON-safe shapes the transport emits (null, bool, num,
/// String, List, Map with stringified keys). Anything else falls back to
/// its `toString()` so fingerprinting never throws.
String _canonicalJson(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is num) return value.toString();
  if (value is String) return '"${_escape(value)}"';
  if (value is List) {
    return '[${value.map(_canonicalJson).join(',')}]';
  }
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList()..sort();
    final parts = <String>[
      for (final k in keys) '"${_escape(k)}":${_canonicalJson(value[k])}',
    ];
    return '{${parts.join(',')}}';
  }
  return '"${_escape(value.toString())}"';
}

String _escape(String s) => s
    .replaceAll(r'\', r'\\')
    .replaceAll('"', r'\"')
    .replaceAll('\n', r'\n')
    .replaceAll('\r', r'\r')
    .replaceAll('\t', r'\t');
