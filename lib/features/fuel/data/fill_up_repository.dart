// T-201 Slice 3 — FillUp local persistence.
//
// Single entry point: create(). Everything else (reading fill-ups, updating
// the sync lifecycle, marking pushed) lives in later tickets.
//
// D-S3-1/A: bikeId is NOT stored in the FillUps table. It travels only as
// far as SyncQueueEntries.parentPath = 'users/{ownerUid}/bikes/{bikeId}'.
//
// D-S3-2/A: fill-up counter is incremented atomically inside the same
// transaction as the FillUp insert, using an upsert on RiderMetrics.
//
// D-S3-3/B: timestamp is the event time; it is stored as-is and emitted
// to Firestore unchanged via FillUp.toFirestore().

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/models/fill_up.dart';

const String _entityTypeFillUp = 'fill_up';
const String _entityTypeRiderMetrics = 'rider_metrics';
const String _operationCreate = 'create';
const String _syncStatusPending = 'pending';

class FillUpRepository {
  FillUpRepository(this._db);

  final AppDatabase _db;

  /// Persists [fillUp] locally and enqueues both a fill_up push and a
  /// rider_metrics push. All three writes are atomic inside one
  /// runRiderWrite / transaction.
  ///
  /// [bikeId] is used only to construct the Firestore parent path; it is
  /// never stored on the FillUps row (D-S3-1/A).
  ///
  /// [ownerUid] is the authenticated rider's Firebase UID, captured now
  /// so the sync worker never has to look it up later.
  Future<void> create({
    required FillUp fillUp,
    required String bikeId,
    required String ownerUid,
  }) {
    return _db.runRiderWrite(() async {
      final now = DateTime.now();

      await _db.transaction(() async {
        // 1. Insert the FillUp row.
        await _db.into(_db.fillUps).insert(
          FillUpsCompanion.insert(
            id: fillUp.id,
            timestamp: fillUp.timestamp,
            litres: fillUp.litres,
            odometerKm: fillUp.odometerKm,
            isFullTank: Value(fillUp.isFullTank),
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
        //    Delete-then-insert keeps only one pending metrics entry: the queue
        //    table uses an autoincrement PK so insertOnConflictUpdate would
        //    always insert a new row, never replace a pending one.
        await (_db.delete(_db.syncQueueEntries)
              ..where(
                (t) =>
                    t.ownerUid.equals(ownerUid) &
                    t.entityType.equals(_entityTypeRiderMetrics),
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
  }
}
