// T-201 Slice 3 — outbound sync queue processor.
//
// Reads pending SyncQueueEntries for a given ownerUid, reconstructs each
// entity from its Drift table, and pushes it to Firestore via [SyncWriter].
//
// [SyncWriter] is a typedef so tests can inject a stub without touching
// Firestore. Production callers pass [firestoreSyncWriter].
//
// Backoff: entries that have previously failed are skipped until
// lastAttemptedAt + backoffDuration(retryCount) has elapsed. The caller
// determines how often to call [processPending] — this class never schedules.

import 'package:drift/drift.dart' show Value, Expression;

import '../database/app_database.dart';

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
    case 'rider_metrics':
      return 'riderMetrics';
    default:
      throw ArgumentError('Unknown entityType: $entityType');
  }
}

class SyncQueueProcessor {
  SyncQueueProcessor(this._db, this._write);

  final AppDatabase _db;
  final SyncWriter _write;

  /// Processes all pending (and retry-eligible failed) queue entries for
  /// [ownerUid]. Skips entries still within their backoff window.
  ///
  /// Returns normally regardless of individual push failures.
  Future<void> processPending(String ownerUid) async {
    final entries = await (_db.select(_db.syncQueueEntries)
          ..where(
            (t) => Expression.and([
                t.ownerUid.equals(ownerUid),
                t.syncStatus.isIn(['pending', 'failed']),
              ]),
          ))
        .get();

    final now = DateTime.now();

    for (final entry in entries) {
      // Backoff check: skip if the last attempt is too recent.
      final last = entry.lastAttemptedAt;
      if (last != null) {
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
      await _write(path, data);
      await _onSuccess(entry);
    } on Exception catch (e) {
      await _onFailure(entry, attemptedAt, e.toString());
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

      case 'rider_metrics':
        final row = await (_db.select(_db.riderMetrics)
              ..where((t) => t.ownerUid.equals(entry.entityId)))
            .getSingleOrNull();
        if (row == null) return null;
        return {
          'fillUpsLogged': row.fillUpsLogged,
          'updatedAt': row.updatedAt,
        };

      default:
        return null;
    }
  }

  Future<void> _onSuccess(SyncQueueEntryRow entry) async {
    // Mark fill_up row as no longer pending.
    if (entry.entityType == 'fill_up') {
      await (_db.update(_db.fillUps)
            ..where((t) => t.id.equals(entry.entityId)))
          .write(const FillUpsCompanion(pendingSync: Value(false)));
    }
    // Remove the queue entry.
    await (_db.delete(_db.syncQueueEntries)
          ..where((t) => t.id.equals(entry.id)))
        .go();
  }

  Future<void> _onFailure(
    SyncQueueEntryRow entry,
    DateTime attemptedAt,
    String reason,
  ) async {
    await (_db.update(_db.syncQueueEntries)
          ..where((t) => t.id.equals(entry.id)))
        .write(
          SyncQueueEntriesCompanion(
            syncStatus: const Value('failed'),
            retryCount: Value(entry.retryCount + 1),
            errorReason: Value(reason),
            lastAttemptedAt: Value(attemptedAt),
          ),
        );
  }
}
