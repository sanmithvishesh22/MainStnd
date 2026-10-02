// T-305 — ServiceRecordRepository (local-first) tests.
//
// In-memory Drift database, real repository. No Firestore, no network.
// Mirrors fill_up_repository_test.dart deliberately: create/commit,
// odometer validation, ownership isolation, queue shape, counter
// semantics.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/maintenance/data/service_record_repository.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_record.dart';
import 'package:uuid/uuid.dart';

ServiceRecord _record({
  String? id,
  int odometerKm = 5000,
  DateTime? serviceDate,
  List<String> items = const ['engineOil'],
}) => ServiceRecord(
  id: id ?? const Uuid().v4(),
  serviceType: 'Oil change',
  odometerKm: odometerKm,
  serviceDate: serviceDate ?? DateTime(2026, 9, 20, 10),
  costInr: 1200,
  serviceNumber: 3,
  maintenanceItems: items,
  workshop: 'City Motors',
  notes: 'done',
  isScheduledRepair: true,
);

void main() {
  late AppDatabase db;
  late ServiceRecordRepository repo;
  late int drainsRequested;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    drainsRequested = 0;
    repo = ServiceRecordRepository(
      db,
      onSyncEnqueued: () => drainsRequested++,
    );
  });

  tearDown(() => db.close());

  Future<List<SyncQueueEntryRow>> queueRows() =>
      db.select(db.syncQueueEntries).get();

  test('valid creation persists the row with all fields', () async {
    await repo.create(
      record: _record(),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    final rows = await db.select(db.serviceRecords).get();
    expect(rows, hasLength(1));
    final row = rows.single;
    expect(row.bikeId, 'bike-1');
    expect(row.serviceType, 'Oil change');
    expect(row.odometerKm, 5000);
    expect(row.serviceDate, DateTime(2026, 9, 20, 10));
    expect(row.costInr, 1200);
    expect(row.serviceNumber, 3);
    expect(List<String>.from(row.maintenanceItems), ['engineOil']);
    expect(row.workshop, 'City Motors');
    expect(row.notes, 'done');
    expect(row.isScheduledRepair, isTrue);
    expect(row.pendingSync, isTrue);
    expect(row.authoritativeUpdatedAt, isNull);
  });

  test('creation enqueues service_record + coalesced rider_metrics', () async {
    await repo.create(
      record: _record(),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    final rows = await queueRows();
    expect(rows, hasLength(2));
    final service = rows.firstWhere((r) => r.entityType == 'service_record');
    expect(service.ownerUid, 'uid-1');
    expect(service.parentPath, 'users/uid-1/bikes/bike-1');
    expect(service.syncStatus, 'pending');
    final metrics = rows.firstWhere((r) => r.entityType == 'rider_metrics');
    expect(metrics.ownerUid, 'uid-1');
    expect(metrics.syncStatus, 'pending');
  });

  test('creation requests exactly one drain', () async {
    await repo.create(
      record: _record(),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    expect(drainsRequested, 1);
  });

  test('second creation coalesces to one metrics entry, keeps both rows',
      () async {
    await repo.create(
      record: _record(),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );
    await repo.create(
      record: _record(odometerKm: 6000),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    final rows = await queueRows();
    expect(
      rows.where((r) => r.entityType == 'service_record'),
      hasLength(2),
    );
    expect(
      rows.where((r) => r.entityType == 'rider_metrics'),
      hasLength(1),
    );
  });

  test('counter increments once per local commit, survives restart',
      () async {
    await repo.create(
      record: _record(),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );
    await repo.create(
      record: _record(odometerKm: 6000),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    // Same database, fresh repository = process restart.
    final fresh = ServiceRecordRepository(db);
    await fresh.create(
      record: _record(odometerKm: 7000),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    final metrics = await db.select(db.riderMetrics).getSingle();
    expect(metrics.ownerUid, 'uid-1');
    expect(metrics.servicesLogged, 3);
    expect(metrics.fillUpsLogged, 0);
  });

  test('decreasing odometer at the tip is rejected and writes nothing',
      () async {
    await repo.create(
      record: _record(odometerKm: 5000),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    try {
      await repo.create(
        record: _record(odometerKm: 4999),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
      fail('expected ServiceOdometerDecreasedException');
    } on ServiceOdometerDecreasedException catch (e) {
      expect(e.previousOdometerKm, 5000);
      expect(e.attemptedOdometerKm, 4999);
    }

    // Rollback: no row, no queue entry, no counter bump, no drain.
    expect(await db.select(db.serviceRecords).get(), hasLength(1));
    expect(await queueRows(), hasLength(2));
    expect(
      (await db.select(db.riderMetrics).getSingle()).servicesLogged,
      1,
    );
    expect(drainsRequested, 1);
  });

  test('back-dated service below the tip is accepted for reordering',
      () async {
    await repo.create(
      record: _record(
        odometerKm: 5000,
        serviceDate: DateTime(2026, 9, 20, 10),
      ),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    await repo.create(
      record: _record(
        odometerKm: 4800,
        serviceDate: DateTime(2026, 8, 10, 10),
      ),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    expect(await db.select(db.serviceRecords).get(), hasLength(2));
  });

  test('first service for a bike is always accepted', () async {
    await repo.create(
      record: _record(odometerKm: 0),
      bikeId: 'new-bike',
      ownerUid: 'uid-1',
    );

    expect(await db.select(db.serviceRecords).get(), hasLength(1));
  });

  test('other owner rows are untouched by this owner writes', () async {
    await repo.create(
      record: _record(),
      bikeId: 'bike-1',
      ownerUid: 'uid-A',
    );

    final rows = await queueRows();
    expect(rows.map((r) => r.ownerUid).toSet(), {'uid-A'});
    expect(
      (await db.select(db.riderMetrics).getSingle()).ownerUid,
      'uid-A',
    );
  });

  test('readByBike returns oldest-first, watchByBike newest-first', () async {
    await repo.create(
      record: _record(serviceDate: DateTime(2026, 9, 20, 10)),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );
    await repo.create(
      record: _record(serviceDate: DateTime(2026, 9, 10, 10)),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    final ordered = await repo.readByBike('bike-1');
    expect(ordered.map((r) => r.serviceDate.day).toList(), [10, 20]);
    final watched = await repo.watchByBike('bike-1').first;
    expect(watched.map((r) => r.serviceDate.day).toList(), [20, 10]);
  });

  test('fromMap parses items and optional fields, toFirestore writes them',
      () async {
    final record = ServiceRecord.fromMap('r1', {
      'serviceType': 'Chain',
      'odometerKm': 9000,
      'serviceDate': DateTime(2026, 9, 1, 10),
      'maintenanceItems': ['chain', 'sprockets'],
      'workshop': 'Shop',
      'notes': 'n',
      'isScheduledRepair': false,
    });
    expect(record.maintenanceItems, ['chain', 'sprockets']);
    expect(record.workshop, 'Shop');
    expect(record.isScheduledRepair, isFalse);

    final map = record.toFirestore();
    expect(map['maintenanceItems'], ['chain', 'sprockets']);
    expect(map['workshop'], 'Shop');
    expect(map['isScheduledRepair'], isFalse);

    final bare = ServiceRecord.fromMap('r2', {
      'serviceType': 'Check',
      'odometerKm': 1000,
      'serviceDate': DateTime(2026, 9, 1, 10),
    });
    expect(bare.maintenanceItems, isEmpty);
    expect(bare.toFirestore().containsKey('maintenanceItems'), isFalse);
  });
}
