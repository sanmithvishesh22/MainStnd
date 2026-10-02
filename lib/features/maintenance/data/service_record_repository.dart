// T-305 — ServiceRecord local persistence.
//
// Single write entry point: create(). Mirrors FillUpRepository.create
// deliberately: one runRiderWrite -> one transaction -> validation,
// insert, queue enqueue, counter increment — then one debounced drain
// request outside the mutex. The T-201 write architecture is reused
// unchanged; only the entity differs.
//
// Odometer validation mirrors T-202 with one service-specific rule: the
// new reading is compared against the latest stored service for the
// bike by serviceDate, and only when the new serviceDate is at or after
// it (tip-append). An older-dated back-fill is accepted so history can
// be reordered rather than appended (T-307); with no previous service
// for the bike the write is accepted. A rejected write throws before
// any row is written, so the transaction rolls back with no record row,
// no sync queue entry, and no counter increment.

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/models/service_record.dart';

const String _entityTypeServiceRecord = 'service_record';
const String _entityTypeRiderMetrics = 'rider_metrics';
const String _operationCreate = 'create';
const String _syncStatusPending = 'pending';

/// Thrown by [ServiceRecordRepository.create] when a new service's
/// odometer reading is lower than the latest stored service reading for
/// the bike and the new service is not back-dated before it.
///
/// Carries [previousOdometerKm] — the reading it was compared against —
/// so the UI can name it.
class ServiceOdometerDecreasedException implements Exception {
  const ServiceOdometerDecreasedException({
    required this.previousOdometerKm,
    required this.attemptedOdometerKm,
  });

  /// The latest stored odometer reading (km) this write was compared to.
  final int previousOdometerKm;

  /// The rejected reading (km) the caller tried to store.
  final int attemptedOdometerKm;

  @override
  String toString() =>
      'ServiceOdometerDecreasedException: odometer reading $attemptedOdometerKm km is '
      'lower than the previous service reading of $previousOdometerKm km.';
}

class ServiceRecordRepository {
  ServiceRecordRepository(this._db, {this.onSyncEnqueued});

  final AppDatabase _db;

  /// Called once after a create() successfully commits, to request a debounced
  /// outbound-sync drain (T-201 D4, trigger 1). Same seam as
  /// FillUpRepository: a plain nullable Dart callback keeps the repository
  /// free of Riverpod, Flutter, and the sync coordinator. The composition
  /// layer supplies `ref.read(syncTriggerProvider).requestDrain`.
  final void Function()? onSyncEnqueued;

  /// Persists [record] locally and enqueues both a service_record push
  /// and a rider_metrics push. All writes are atomic inside one
  /// runRiderWrite / transaction.
  ///
  /// [bikeId] is used to construct the Firestore parent path AND is stored
  /// on the ServiceRecords row itself, so the row stays attributable
  /// after its queue entry drains.
  ///
  /// [ownerUid] is the authenticated rider's Firebase UID, captured now
  /// so the sync worker never has to look it up later.
  Future<void> create({
    required ServiceRecord record,
    required String bikeId,
    required String ownerUid,
  }) async {
    await _db.runRiderWrite(() async {
      final now = DateTime.now();

      await _db.transaction(() async {
        // 0. Odometer validation, scoped to this bike: latest stored
        //    service by serviceDate. Tip-appends must not go backwards;
        //    older-dated back-fills are accepted for reordering (T-307).
        final previous = await (_db.select(_db.serviceRecords)
              ..where((t) => t.bikeId.equals(bikeId))
              ..orderBy([(t) => OrderingTerm.desc(t.serviceDate)])
              ..limit(1))
            .getSingleOrNull();
        if (previous != null &&
            !record.serviceDate.isBefore(previous.serviceDate) &&
            record.odometerKm < previous.odometerKm) {
          throw ServiceOdometerDecreasedException(
            previousOdometerKm: previous.odometerKm,
            attemptedOdometerKm: record.odometerKm,
          );
        }

        // 1. Insert the ServiceRecord row.
        await _db.into(_db.serviceRecords).insert(
          ServiceRecordsCompanion.insert(
            id: record.id,
            bikeId: bikeId,
            serviceType: record.serviceType,
            odometerKm: record.odometerKm,
            serviceDate: record.serviceDate,
            costInr: Value(record.costInr?.toDouble()),
            serviceNumber: Value(record.serviceNumber),
            maintenanceItems: Value(
              List<dynamic>.from(record.maintenanceItems),
            ),
            workshop: Value(record.workshop),
            notes: Value(record.notes),
            isScheduledRepair: Value(record.isScheduledRepair),
            updatedAt: now,
          ),
        );

        // 2. Enqueue the service_record push.
        await _db.into(_db.syncQueueEntries).insert(
          SyncQueueEntriesCompanion.insert(
            ownerUid: ownerUid,
            entityType: _entityTypeServiceRecord,
            entityId: record.id,
            parentPath: 'users/$ownerUid/bikes/$bikeId',
            operation: _operationCreate,
            syncStatus: _syncStatusPending,
            createdAt: now,
          ),
        );

        // 3. Increment the service counter (T-207 mechanism: same
        //    RiderMetrics row, same upsert, same coalesced entry shape
        //    as fillUpsLogged — counts only, never content).
        final existing = await (_db.select(_db.riderMetrics)
              ..where((t) => t.ownerUid.equals(ownerUid)))
            .getSingleOrNull();
        final newCount = (existing?.servicesLogged ?? 0) + 1;
        await _db.into(_db.riderMetrics).insertOnConflictUpdate(
          RiderMetricsCompanion.insert(
            ownerUid: ownerUid,
            fillUpsLogged: Value(existing?.fillUpsLogged ?? 0),
            servicesLogged: Value(newCount),
            updatedAt: now,
          ),
        );

        // 4. Enqueue the rider_metrics push so the counter syncs to
        //    Firestore. Same delete-then-insert coalescing as fill-ups:
        //    only 'pending' rows are coalesced (T-201 D10, WP3); a
        //    terminal 'failed' metrics entry is preserved untouched.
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
  }

  /// All local service records for a bike, oldest first. Local rows are
  /// the source of truth for display (offline-readable); pulled remote
  /// rows land in the same table.
  Future<List<ServiceRecord>> readByBike(String bikeId) async {
    final rows = await (_db.select(_db.serviceRecords)
          ..where((t) => t.bikeId.equals(bikeId))
          ..orderBy([(t) => OrderingTerm.asc(t.serviceDate)]))
        .get();
    return rows.map(_toDomain).toList();
  }

  /// Live stream of a bike's local service records, newest first — for
  /// history UI. Same table as [readByBike]; ordering only differs.
  Stream<List<ServiceRecord>> watchByBike(String bikeId) {
    return (_db.select(_db.serviceRecords)
          ..where((t) => t.bikeId.equals(bikeId))
          ..orderBy([(t) => OrderingTerm.desc(t.serviceDate)]))
        .watch()
        .map((rows) => rows.map(_toDomain).toList());
  }

  ServiceRecord _toDomain(ServiceRecordRow row) => ServiceRecord(
    id: row.id,
    serviceType: row.serviceType,
    odometerKm: row.odometerKm,
    serviceDate: row.serviceDate,
    costInr: row.costInr,
    serviceNumber: row.serviceNumber,
    maintenanceItems: row.maintenanceItems.map((e) => e.toString()).toList(),
    workshop: row.workshop,
    notes: row.notes,
    isScheduledRepair: row.isScheduledRepair,
  );
}
