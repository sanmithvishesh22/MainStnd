// T-201 Slice 3 — outbound sync queue processor.
// T-203 — terminal vs retryable failure semantics.
//
// Reads pending SyncQueueEntries for a given ownerUid, reconstructs each
// entity from its Drift table, and pushes it to Firestore via [SyncWriter].
//
// [SyncWriter] is a typedef so tests can inject a stub without touching
// Firestore. Production callers pass [firestoreSyncWriter]
// (core/sync/firestore_sync_writer.dart), which is the only sync file that
// knows about Firebase. This processor is deliberately Firebase-free: it only
// ever catches a typed [SyncFailure] (T-203 D1).
//
// State machine (T-203 D6): 'pending' means retrying, 'failed' means terminal.
// This processor selects 'pending' only. A retryable failure leaves the row
// pending, bumps retryCount and records lastAttemptedAt (so the existing
// exponential backoff applies). A permanent failure moves the row to 'failed'
// with a typed failureCode and is never selected again.
//
// Backoff: pending entries that have previously failed are skipped until
// lastAttemptedAt + backoffDuration(retryCount) has elapsed, unless the
// caller passes bypassBackoff (connectivity-restoration and resume drains:
// an explicit reachability signal re-probes immediately instead of waiting
// out the window). The caller determines how often to call [processPending]
// — this class never schedules.

import 'package:drift/drift.dart' show Expression, Value;

import '../database/app_database.dart';
import 'backend_sync_writer.dart';
import 'sync_failure.dart';

/// Writes one document to Firestore at [path] with [data].
///
/// Must use set() (not create/update) semantics so retries are idempotent.
typedef SyncWriter = Future<void> Function(
  String path,
  Map<String, dynamic> data,
);

/// Backoff durations indexed by retry count (0 = first failure, 1 = second, …).
/// Capped at 30 minutes.
Duration _backoffDuration(int retryCount) {
  if (retryCount <= 0) return Duration.zero;
  const max = Duration(minutes: 30);
  final seconds = 30 * (1 << (retryCount - 1)); // 30s, 60s, 120s, 240s, ...
  return Duration(seconds: seconds) < max ? Duration(seconds: seconds) : max;
}

/// Maps entityType to its Firestore sub-collection name.
String _collectionName(String entityType) {
  switch (entityType) {
    case 'fill_up':
      return 'fillUps';
    case 'service_record':
      return 'serviceRecords';
    case 'document':
      return 'documents';
    case 'ride':
      return 'rides';
    case 'rider_metrics':
      return 'riderMetrics';
    default:
      throw ArgumentError('Unknown entityType: $entityType');
  }
}

/// Queue status values. 'pending' rows are eligible for a push attempt;
/// 'failed' rows are terminal and never selected (T-203 D6).
const String _statusPending = 'pending';
const String _statusFailed = 'failed';

class SyncQueueProcessor {
  SyncQueueProcessor(this._db, this._write, {this._backendWriter});

  final AppDatabase _db;
  final SyncWriter _write;

  /// Optional backend transport (T-301 Slice 2, D301-B7). When present,
  /// backend-routed entries go through it; every other entry keeps the
  /// legacy [_write] path. fill_up, service_record, document, and
  /// rider_metrics are routed: they are the only entityTypes the queue
  /// ever contains (their producers live in FillUpRepository.create,
  /// ServiceRecordRepository.create, and DocumentRepository.create;
  /// Bike/profile writes Firestore directly and never enqueue), so no
  /// broader routing table exists to maintain.
  final BackendSyncWriter? _backendWriter;

  /// Entity types routed through the backend when [_backendWriter] is set.
  /// Anything else keeps the direct Firestore path (future direct-write
  /// entities land here by default — allowlist, not blocklist).
  static bool isBackendRouted(String entityType) =>
      entityType == 'fill_up' ||
      entityType == 'service_record' ||
      entityType == 'document' ||
      entityType == 'rider_metrics';

  /// One in-flight drain per [ownerUid] (T-201 D5). A second call for a uid
  /// already draining joins the running Future instead of starting a second
  /// pass; the entry is cleared on completion (success or throw) so the next
  /// call runs a fresh pass. Keyed by uid, so two different owners drain
  /// independently. This is the only single-flight guard — no `runRiderWrite`
  /// is held around the network I/O (T-201 D5).
  final Map<String, Future<void>> _inFlight = <String, Future<void>>{};

  /// Processes all pending queue entries for [ownerUid], single-flighted per
  /// uid (T-201 D5). Skips entries still within their backoff window unless
  /// [bypassBackoff] is true (explicit connectivity-restoration / resume /
  /// initial drains re-probe immediately; poll and debounced enqueue drains
  /// keep the window so an unreachable backend is not hammered). 'failed'
  /// rows are terminal and are never selected (T-203 D6).
  ///
  /// Returns normally regardless of individual push failures; a pass that
  /// throws still clears the in-flight entry via [Future.whenComplete].
  Future<void> processPending(String ownerUid, {bool bypassBackoff = false}) {
    // Block body (not `=> _inFlight.remove(...)`): whenComplete awaits any
    // Future its action returns, and Map.remove returns the very Future being
    // completed here — an arrow would make it await itself and hang. The block
    // discards that return, so the entry clears and the pass completes.
    //
    // A bypass requested while a normal pass is in flight joins that pass
    // (single-flight); the coordinator schedules the follow-up urgent pass,
    // so the wake-up is never lost.
    return _inFlight[ownerUid] ??= _run(ownerUid, bypassBackoff: bypassBackoff)
        .whenComplete(() {
      _inFlight.remove(ownerUid);
    });
  }

  Future<void> _run(String ownerUid, {bool bypassBackoff = false}) async {
    final entries = await (_db.select(_db.syncQueueEntries)
          ..where(
            (t) => Expression.and([
              t.ownerUid.equals(ownerUid),
              t.syncStatus.equals(_statusPending),
            ]),
          ))
        .get();

    final now = DateTime.now();

    for (final entry in entries) {
      // Backoff check: skip if the last attempt is too recent — unless this
      // is an explicit reachability drain (connectivity restored, resume,
      // initial), which re-probes immediately.
      final last = entry.lastAttemptedAt;
      if (last != null && !bypassBackoff) {
        final eligible = last.add(_backoffDuration(entry.retryCount));
        if (now.isBefore(eligible)) continue;
      }

      await _processEntry(entry, now);
    }
  }

  Future<void> _processEntry(
    SyncQueueEntryRow entry,
    DateTime attemptedAt,
  ) async {
    Map<String, dynamic>? data;
    try {
      data = await _buildPayload(entry);
    } catch (_) {
      // Entity reconstruction failed (e.g. the row was deleted). Skip.
      return;
    }
    if (data == null) return;

    final path =
        '${entry.parentPath}/${_collectionName(entry.entityType)}/${entry.entityId}';

    try {
      final backend = _backendWriter;
      if (backend != null && isBackendRouted(entry.entityType)) {
        final outcome = await backend.writeEntry(
          entry: entry,
          path: path,
          payload: data,
        );
        await _onBackendSuccess(entry, outcome);
      } else {
        await _write(path, data);
        await _onSuccess(entry);
      }
    } on SyncFailure catch (failure) {
      // The edge classified this: permanent → terminal, retryable → stays
      // pending (T-203 D1/D6).
      await _onFailure(entry, attemptedAt, failure);
    } on Exception catch (e) {
      // An unclassified error (e.g. a test stub, or an unexpected client-side
      // error). Retryable by default — never treated as permanent (D1/D4).
      await _onFailure(entry, attemptedAt, SyncFailure.fromUnclassified(e));
    }
  }

  /// Reconstructs the Firestore payload for a queue entry.
  Future<Map<String, dynamic>?> _buildPayload(SyncQueueEntryRow entry) async {
    switch (entry.entityType) {
      case 'fill_up':
        final row = await (_db.select(_db.fillUps)
              ..where((t) => t.id.equals(entry.entityId)))
            .getSingleOrNull();
        if (row == null) return null;
        return {
          'timestamp': row.timestamp,
          'litres': row.litres,
          'odometerKm': row.odometerKm,
          'isFullTank': row.isFullTank,
          'odometerWasReset': row.odometerWasReset,
          if (row.costInr != null) 'costInr': row.costInr,
          if (row.ocrConfidence != null) 'ocrConfidence': row.ocrConfidence,
          'wasManuallyCorrected': row.wasManuallyCorrected,
          if (row.correctedFields.isNotEmpty)
            'correctedFields': row.correctedFields,
          if (row.odometerPhotoUrl != null)
            'odometerPhotoUrl': row.odometerPhotoUrl,
          if (row.pumpMeterPhotoUrl != null)
            'pumpMeterPhotoUrl': row.pumpMeterPhotoUrl,
          if (row.odometerOcrRawText != null)
            'odometerOcrRawText': row.odometerOcrRawText,
          if (row.pumpMeterOcrRawText != null)
            'pumpMeterOcrRawText': row.pumpMeterOcrRawText,
        };

      case 'service_record':
        final row = await (_db.select(_db.serviceRecords)
              ..where((t) => t.id.equals(entry.entityId)))
            .getSingleOrNull();
        if (row == null) return null;
        return {
          'serviceType': row.serviceType,
          'odometerKm': row.odometerKm,
          'serviceDate': row.serviceDate,
          if (row.costInr != null) 'costInr': row.costInr,
          if (row.serviceNumber != null) 'serviceNumber': row.serviceNumber,
          if (row.maintenanceItems.isNotEmpty)
            'maintenanceItems': row.maintenanceItems,
          if (row.workshop != null) 'workshop': row.workshop,
          if (row.notes != null) 'notes': row.notes,
          if (row.isScheduledRepair != null)
            'isScheduledRepair': row.isScheduledRepair,
        };

      case 'document':
        final row = await (_db.select(_db.riderDocuments)
              ..where((t) => t.id.equals(entry.entityId)))
            .getSingleOrNull();
        if (row == null) return null;
        return {
          'docType': row.docType,
          'docNumber': row.docNumber,
          'issueDate': row.issueDate,
          'expiryDate': row.expiryDate,
          if (row.claimNumber != null) 'claimNumber': row.claimNumber,
          if (row.issuer != null) 'issuer': row.issuer,
          if (row.photoUrls.isNotEmpty) 'photoUrls': row.photoUrls,
        };

      case 'ride':
        final row = await (_db.select(_db.rides)
              ..where((t) => t.id.equals(entry.entityId)))
            .getSingleOrNull();
        if (row == null) return null;
        // Only finalized rides push (T-403): a queue entry whose row
        // lost its figures (or was never finalized) is skipped like a
        // deleted entity — never pushed half-formed.
        if (row.endedAt == null || row.distanceKm == null) return null;
        return {
          'status': row.status,
          'startTime': row.startedAt,
          'endTime': row.endedAt,
          'distanceKm': row.distanceKm,
          'pointCount': row.pointCount,
          if (row.trackBlob != null) 'trackBlob': row.trackBlob,
        };

      case 'rider_metrics':
        final row = await (_db.select(_db.riderMetrics)
              ..where((t) => t.ownerUid.equals(entry.entityId)))
            .getSingleOrNull();
        if (row == null) return null;
        return {
          'fillUpsLogged': row.fillUpsLogged,
          'servicesLogged': row.servicesLogged,
          'updatedAt': row.updatedAt,
        };

      default:
        return null;
    }
  }

  Future<void> _onSuccess(SyncQueueEntryRow entry) async {
    // Mark fill_up / service_record / document / ride rows as no
    // longer pending.
    //
    // ONE transaction commits the flag clear and the queue ack together:
    // the two-statement shape used to let a kill land between them,
    // leaving a cleared flag beside a surviving queue entry (observed on
    // a physical device: pendingSync false with the entry still pending).
    // The backend path below already commits atomically; this converges
    // the legacy path onto the same guarantee.
    await _db.transaction(() async {
      if (entry.entityType == 'fill_up') {
        await (_db.update(_db.fillUps)
              ..where((t) => t.id.equals(entry.entityId)))
            .write(const FillUpsCompanion(pendingSync: Value(false)));
      }
      if (entry.entityType == 'service_record') {
        await (_db.update(_db.serviceRecords)
              ..where((t) => t.id.equals(entry.entityId)))
            .write(const ServiceRecordsCompanion(pendingSync: Value(false)));
      }
      if (entry.entityType == 'document') {
        await (_db.update(_db.riderDocuments)
              ..where((t) => t.id.equals(entry.entityId)))
            .write(const RiderDocumentsCompanion(pendingSync: Value(false)));
      }
      if (entry.entityType == 'ride') {
        await (_db.update(_db.rides)
              ..where((t) => t.id.equals(entry.entityId)))
            .write(const RidesCompanion(pendingSync: Value(false)));
      }
      // Remove the queue entry.
      await (_db.delete(_db.syncQueueEntries)
            ..where((t) => t.id.equals(entry.id)))
          .go();
    });
  }

  /// Backend success (T-301 Slice 2, D301-1/D301-5).
  ///
  /// ONE transaction commits the authoritative timestamp, the pendingSync
  /// clear, and the queue ack together, so success can never leave the
  /// queue removed without the timestamp or vice versa. (The legacy path
  /// above keeps its historical two-statement shape; convergence there
  /// rests on idempotent set(), unchanged.)
  ///
  /// Only fill_up, service_record, and document rows store the
  /// authoritative timestamp. rider_metrics is derived from local rows
  /// and never an LWW source (D301-5): its queue row is acknowledged and
  /// the returned timestamp is not stored. Event timestamp and
  /// device-clock updatedAt are untouched.
  Future<void> _onBackendSuccess(
    SyncQueueEntryRow entry,
    BackendWriteOutcome outcome,
  ) async {
    await _db.transaction(() async {
      if (entry.entityType == 'fill_up') {
        await (_db.update(_db.fillUps)
              ..where((t) => t.id.equals(entry.entityId)))
            .write(FillUpsCompanion(
              pendingSync: const Value(false),
              authoritativeUpdatedAt: Value(outcome.authoritativeUpdatedAt),
            ));
      }
      if (entry.entityType == 'service_record') {
        await (_db.update(_db.serviceRecords)
              ..where((t) => t.id.equals(entry.entityId)))
            .write(ServiceRecordsCompanion(
              pendingSync: const Value(false),
              authoritativeUpdatedAt: Value(outcome.authoritativeUpdatedAt),
            ));
      }
      if (entry.entityType == 'document') {
        await (_db.update(_db.riderDocuments)
              ..where((t) => t.id.equals(entry.entityId)))
            .write(RiderDocumentsCompanion(
              pendingSync: const Value(false),
              authoritativeUpdatedAt: Value(outcome.authoritativeUpdatedAt),
            ));
      }
      await (_db.delete(_db.syncQueueEntries)
            ..where((t) => t.id.equals(entry.id)))
          .go();
    });
  }

  /// Records the outcome of a failed push (T-203 D6).
  ///
  /// Permanent failure → the row moves to the terminal 'failed' state carrying
  /// the typed [SyncFailure.code]; it is never selected again. Retryable
  /// failure → the row stays 'pending', retryCount is bumped and
  /// lastAttemptedAt is recorded so the existing exponential backoff applies.
  /// Either way the local entity row is left untouched (never destroyed in
  /// response to an error) and the raw error is preserved in errorReason for
  /// the log — the rider-facing message is derived from [failureCode], never
  /// from this string.
  Future<void> _onFailure(
    SyncQueueEntryRow entry,
    DateTime attemptedAt,
    SyncFailure failure,
  ) async {
    final update = _db.update(_db.syncQueueEntries)
      ..where((t) => t.id.equals(entry.id));

    if (failure.isPermanent) {
      await update.write(
        SyncQueueEntriesCompanion(
          syncStatus: const Value(_statusFailed),
          failureCode: Value(failure.code),
          retryCount: Value(entry.retryCount + 1),
          errorReason: Value(failure.logRepresentation),
          lastAttemptedAt: Value(attemptedAt),
        ),
      );
    } else {
      // Stays pending. syncStatus is intentionally not written — the row keeps
      // its 'pending' state. failureCode stays null: it is reserved for the
      // terminal classification only.
      await update.write(
        SyncQueueEntriesCompanion(
          retryCount: Value(entry.retryCount + 1),
          errorReason: Value(failure.logRepresentation),
          lastAttemptedAt: Value(attemptedAt),
        ),
      );
    }
  }
}
