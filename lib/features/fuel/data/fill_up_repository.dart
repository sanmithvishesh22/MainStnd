// T-201 Slice 3 — FillUp local persistence.
// T-202 — write-time odometer validation, reset/replacement handling, and the
//         minimal local read path for the mileage calculator.
//
// Single write entry point: create(). T-202 adds a read path
// (readAllByTimestamp) and odometer-decrease validation; the T-201 write
// architecture (one runRiderWrite -> one transaction -> insert + queue + counter)
// is unchanged.
//
// D-S3-1/A (amended by T-304 Slice 1, T-304 D1): bikeId was originally NOT
// stored in the FillUps table and travelled only as SyncQueueEntries.
// parentPath = 'users/{ownerUid}/bikes/{bikeId}'. From schema v7 on it is
// ALSO stored on the FillUps row itself, so rows stay attributable after
// their queue entry is drained. Pre-v7 rows read NULL (unattributed, never
// fabricated). The parentPath routing is unchanged.
//
// D-S3-2/A: fill-up counter is incremented atomically inside the same
// transaction as the FillUp insert, using an upsert on RiderMetrics.
//
// D-S3-3/B: timestamp is the event time; it is stored as-is and emitted
// to Firestore unchanged via FillUp.toFirestore().

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/models/fill_up.dart';
import 'legacy_timestamp_repair.dart';

const String _entityTypeFillUp = 'fill_up';
const String _entityTypeRiderMetrics = 'rider_metrics';
const String _operationCreate = 'create';
const String _syncStatusPending = 'pending';

/// Thrown by [FillUpRepository.create] when a new fill-up's odometer reading is
/// lower than the most recent stored reading and the rider did NOT mark it as a
/// reset/replacement ([FillUp.odometerWasReset] == false).
///
/// Carries [previousOdometerKm] -- the reading it was compared against -- so
/// the UI can name it. Thrown before any row is written, inside the create()
/// transaction, so the write rolls back with no FillUp row, no sync queue
/// entry, and no counter increment.
class OdometerDecreasedException implements Exception {
  const OdometerDecreasedException({
    required this.previousOdometerKm,
    required this.attemptedOdometerKm,
  });

  /// The most recent stored odometer reading (km) this write was compared to.
  final int previousOdometerKm;

  /// The rejected reading (km) the caller tried to store.
  final int attemptedOdometerKm;

  @override
  String toString() =>
      'OdometerDecreasedException: odometer reading $attemptedOdometerKm km is '
      'lower than the previous reading of $previousOdometerKm km. Mark the '
      'fill-up as a reset if the odometer was reset or replaced.';
}

class FillUpRepository {
  FillUpRepository(this._db, {this.onSyncEnqueued, this.onFillUpCommitted});

  final AppDatabase _db;

  /// Called once after a create() successfully commits, to request a debounced
  /// outbound-sync drain (T-201 D4, trigger 1). A plain nullable Dart callback
  /// keeps the repository free of Riverpod, Flutter, and the sync coordinator,
  /// and lets tests construct it without one. The composition layer supplies
  /// `ref.read(syncTriggerProvider).requestDrain`.
  final void Function()? onSyncEnqueued;

  /// Called once after a create() successfully commits, with the saved
  /// fill-up's owner, bike, and odometer reading. A plain nullable Dart
  /// callback like [onSyncEnqueued]: this repository stays Firestore-free
  /// (its tests use an in-memory Drift database with no network), and the
  /// composition root supplies the cross-feature wiring (bike odometer
  /// synchronization, which lives in the Firestore-backed BikeRepository).
  ///
  /// Invoked outside the rider-write mutex and the transaction, only on
  /// success: a rejected odometer reading or any transaction failure
  /// rethrows before this line, exactly like [onSyncEnqueued]. Must handle
  /// its own errors — an exception here propagates to the create() caller.
  final Future<void> Function({
    required String ownerUid,
    required String bikeId,
    required int odometerKm,
  })? onFillUpCommitted;

  /// Persists [fillUp] locally and enqueues both a fill_up push and a
  /// rider_metrics push. All writes are atomic inside one runRiderWrite /
  /// transaction.
  ///
  /// T-202 validation runs inside that same critical section, before the row
  /// is inserted: the new [FillUp.odometerKm] is compared against the latest
  /// existing fill-up for [bikeId] by timestamp. If there is no previous
  /// fill-up for this bike, or [FillUp.odometerWasReset] is true (new odometer
  /// series), the write is accepted. Otherwise a strictly-decreasing reading
  /// throws [OdometerDecreasedException] and the transaction rolls back.
  /// Pre-v7 rows with NULL bikeId never participate (T-304 D1).
  ///
  /// [bikeId] is used to construct the Firestore parent path AND is stored
  /// on the FillUps row itself (T-304 Slice 1, T-304 D1), so the row stays
  /// attributable after its queue entry drains.
  ///
  /// [ownerUid] is the authenticated rider's Firebase UID, captured now
  /// so the sync worker never has to look it up later.
  Future<void> create({
    required FillUp fillUp,
    required String bikeId,
    required String ownerUid,
  }) async {
    await _db.runRiderWrite(() async {
      final now = DateTime.now();

      await _db.transaction(() async {
        // 0. T-202 odometer validation, scoped to this bike (T-304 Slice 2).
        //    'previous' is the latest fill-up for [bikeId] by timestamp.
        //    NULL-bikeId (pre-v7) rows never match (T-304 D1): unknown
        //    history is excluded, not assigned. No previous -> accept (first
        //    fill-up). Reset flag -> accept (new series). Strict decrease ->
        //    reject.
        final previous = await (_db.select(_db.fillUps)
              ..where((t) => t.bikeId.equals(bikeId))
              ..orderBy([(t) => OrderingTerm.desc(t.timestamp)])
              ..limit(1))
            .getSingleOrNull();
        if (previous != null &&
            !fillUp.odometerWasReset &&
            fillUp.odometerKm < previous.odometerKm) {
          throw OdometerDecreasedException(
            previousOdometerKm: previous.odometerKm,
            attemptedOdometerKm: fillUp.odometerKm,
          );
        }

        // 1. Insert the FillUp row.
        await _db.into(_db.fillUps).insert(
          FillUpsCompanion.insert(
            id: fillUp.id,
            bikeId: Value(bikeId),
            timestamp: fillUp.timestamp,
            litres: fillUp.litres,
            odometerKm: fillUp.odometerKm,
            isFullTank: Value(fillUp.isFullTank),
            odometerWasReset: Value(fillUp.odometerWasReset),
            costInr: Value(fillUp.costInr?.toDouble()),
            ocrConfidence: Value(fillUp.ocrConfidence),
            wasManuallyCorrected: Value(fillUp.wasManuallyCorrected),
            correctedFields: Value(
              List<dynamic>.from(fillUp.correctedFields),
            ),
            odometerPhotoUrl: Value(fillUp.odometerPhotoUrl),
            pumpMeterPhotoUrl: Value(fillUp.pumpMeterPhotoUrl),
            odometerOcrRawText: Value(fillUp.odometerOcrRawText),
            pumpMeterOcrRawText: Value(fillUp.pumpMeterOcrRawText),
            updatedAt: now,
          ),
        );

        // 2. Enqueue the fill_up push.
        await _db.into(_db.syncQueueEntries).insert(
          SyncQueueEntriesCompanion.insert(
            ownerUid: ownerUid,
            entityType: _entityTypeFillUp,
            entityId: fillUp.id,
            parentPath: 'users/$ownerUid/bikes/$bikeId',
            operation: _operationCreate,
            syncStatus: _syncStatusPending,
            createdAt: now,
          ),
        );

        // 3. Increment the fill-up counter (D-S3-2/A).
        //    Upsert: first fill-up for this rider creates the row.
        final existing = await (_db.select(_db.riderMetrics)
              ..where((t) => t.ownerUid.equals(ownerUid)))
            .getSingleOrNull();
        final newCount = (existing?.fillUpsLogged ?? 0) + 1;
        await _db.into(_db.riderMetrics).insertOnConflictUpdate(
          RiderMetricsCompanion.insert(
            ownerUid: ownerUid,
            fillUpsLogged: Value(newCount),
            updatedAt: now,
          ),
        );

        // 4. Enqueue the rider_metrics push so the counter syncs to Firestore.
        //    entityId = ownerUid (one metrics doc per rider, keyed by uid).
        //    Delete-then-insert keeps only one PENDING metrics entry: the queue
        //    table uses an autoincrement PK so insertOnConflictUpdate would
        //    always insert a new row, never replace a pending one.
        //
        //    Only 'pending' rows are coalesced (T-201 D10, WP3). A terminal
        //    'failed' metrics entry is a permanent rejection the rider has not
        //    yet seen (T-203 D6 / Architecture.md § "a rejected write must
        //    surface"): it is preserved with its failureCode, still counted by
        //    SyncQueueRepository.failedCount, and never auto-retried. The new
        //    metric state below is a genuinely new outbound operation and gets
        //    its own pending entry.
        await (_db.delete(_db.syncQueueEntries)
              ..where(
                (t) =>
                    t.ownerUid.equals(ownerUid) &
                    t.entityType.equals(_entityTypeRiderMetrics) &
                    t.syncStatus.equals(_syncStatusPending),
              ))
            .go();
        await _db.into(_db.syncQueueEntries).insert(
          SyncQueueEntriesCompanion.insert(
            ownerUid: ownerUid,
            entityType: _entityTypeRiderMetrics,
            entityId: ownerUid,
            parentPath: 'users/$ownerUid',
            operation: _operationCreate,
            syncStatus: _syncStatusPending,
            createdAt: now,
          ),
        );
      });
    });

    // The atomic write committed. Request a debounced drain here — OUTSIDE the
    // rider-write mutex and the transaction — so it fires only on success: a
    // rejected odometer reading or any transaction failure rethrows above and
    // never reaches this line. One drain request per create(), no matter how
    // many queue entries the write produced (T-201 D4, trigger 1).
    onSyncEnqueued?.call();

    // Odometer synchronization seam: one invocation per committed create(),
    // carrying the saved reading for the composition root to reconcile
    // against the bike's persisted odometer. Null keeps historical behavior.
    await onFillUpCommitted?.call(
      ownerUid: ownerUid,
      bikeId: bikeId,
      odometerKm: fillUp.odometerKm,
    );
  }

  /// T-202: all local fill-ups as domain [FillUp]s, oldest first.
  ///
  /// Read-only input for the mileage calculator. Mutates nothing, so it does
  /// not run under the rider-write mutex. Returns all bikes' fill-ups
  /// (including NULL-bikeId pre-v7 rows). Callers that need per-bike mileage
  /// should use [readByBike] instead.
  Future<List<FillUp>> readAllByTimestamp() async {
    final rows = await (_db.select(_db.fillUps)
          ..orderBy([(t) => OrderingTerm.asc(t.timestamp)]))
        .get();
    return rows.map(_toDomain).toList();
  }

  /// T-304 Slice 1: local fill-ups for one bike as domain [FillUp]s, in the
  /// same order as [readAllByTimestamp]. Rows whose bikeId is NULL (pre-v7,
  /// unattributed per T-304 D1) never match: unknown history is excluded,
  /// not assigned.
  ///
  /// Read-only like [readAllByTimestamp]; no mutex.
  ///
  /// Oldest-first: the mileage calculator input. History UI must use
  /// [readByBikeNewestFirst] instead.
  Future<List<FillUp>> readByBike(String bikeId) async {
    final rows = await (_db.select(_db.fillUps)
          ..where((t) => t.bikeId.equals(bikeId))
          ..orderBy([(t) => OrderingTerm.asc(t.timestamp)]))
        .get();
    return rows.map(_toDomain).toList();
  }

  /// Local fill-ups for one bike, newest first — for history UI. Same table
  /// and filter as [readByBike]; ordering only differs (mirrors the
  /// ServiceRecord readByBike/watchByBike split).
  ///
  /// Primary key is the event [FillUp.timestamp] descending (never
  /// insertion order or `updatedAt`). Equal timestamps break deterministically
  /// by stable id descending, consistent with the pull cursor's
  /// (timestamp, docId) tie-break. SQLite sorts NULL timestamps last in
  /// descending order, so undated rows never jump above valid recent records.
  /// Read-only; no mutex. Fuel maths and monthly summaries are
  /// order-independent, so only display order changes.
  Future<List<FillUp>> readByBikeNewestFirst(String bikeId) async {
    final rows = await (_db.select(_db.fillUps)
          ..where((t) => t.bikeId.equals(bikeId))
          ..orderBy([
            (t) => OrderingTerm.desc(t.timestamp),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .get();
    return rows.map(_toDomain).toList();
  }

  /// One-shot-tolerant repair for timestamps corrupted by the retired
  /// offset-less backend serialization (local walls stored as UTC): see
  /// [repairLegacyFillUpTimestamps]. Idempotent — re-running repairs
  /// nothing — so it is safe to run on every startup; returns the number
  /// of rows repaired. Never throws for missing owners/metrics (those rows
  /// are fixed locally but not re-queued).
  Future<int> repairLegacyOffsetShiftedTimestamps({
    Duration Function(DateTime)? zoneOffsetOverride,
  }) =>
      repairLegacyFillUpTimestamps(
        _db,
        zoneOffsetOverride: zoneOffsetOverride,
      );

  FillUp _toDomain(FillUpRow row) => FillUp(
        id: row.id,
        bikeId: row.bikeId,
        timestamp: row.timestamp,
        litres: row.litres,
        odometerKm: row.odometerKm,
        isFullTank: row.isFullTank,
        odometerWasReset: row.odometerWasReset,
        costInr: row.costInr,
        ocrConfidence: row.ocrConfidence,
        wasManuallyCorrected: row.wasManuallyCorrected,
        correctedFields:
            row.correctedFields.map((e) => e as String).toList(),
        odometerPhotoUrl: row.odometerPhotoUrl,
        pumpMeterPhotoUrl: row.pumpMeterPhotoUrl,
        odometerOcrRawText: row.odometerOcrRawText,
        pumpMeterOcrRawText: row.pumpMeterOcrRawText,
        authoritativeUpdatedAt: row.authoritativeUpdatedAt,
      );
}
