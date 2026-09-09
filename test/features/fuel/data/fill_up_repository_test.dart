// T-201 Slice 3 — FillUpRepository tests.
//
// All tests use an in-memory Drift database; no Firestore, no network.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/fuel/data/fill_up_repository.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';
import 'package:uuid/uuid.dart';

void main() {
  late AppDatabase db;
  late FillUpRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = FillUpRepository(db);
  });

  tearDown(() => db.close());

  FillUp makeFillUp({String? id}) => FillUp(
    id: id ?? const Uuid().v4(),
    timestamp: DateTime(2026, 9, 9, 10, 0),
    litres: 10.5,
    odometerKm: 5000,
    isFullTank: true,
    costInr: 1050.0,
  );

  test('create() inserts a FillUp row', () async {
    final fillUp = makeFillUp();
    await repo.create(
      fillUp: fillUp,
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    final rows = await db.select(db.fillUps).get();
    expect(rows, hasLength(1));
    final row = rows.first;
    expect(row.id, fillUp.id);
    expect(row.litres, 10.5);
    expect(row.odometerKm, 5000);
    expect(row.isFullTank, isTrue);
    expect(row.pendingSync, isTrue);
    expect(row.retryCount, 0);
  });

  test('create() enqueues a fill_up sync entry with correct parentPath', () async {
    final fillUp = makeFillUp();
    await repo.create(
      fillUp: fillUp,
      bikeId: 'bike-42',
      ownerUid: 'uid-1',
    );

    final entries = await db.select(db.syncQueueEntries).get();
    final fillUpEntry = entries.firstWhere((e) => e.entityType == 'fill_up');
    expect(fillUpEntry.entityId, fillUp.id);
    expect(fillUpEntry.parentPath, 'users/uid-1/bikes/bike-42');
    expect(fillUpEntry.syncStatus, 'pending');
    expect(fillUpEntry.ownerUid, 'uid-1');
  });

  test('create() increments fill-up counter from 0 to 1', () async {
    await repo.create(
      fillUp: makeFillUp(),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    final metrics = await db.select(db.riderMetrics).get();
    expect(metrics, hasLength(1));
    expect(metrics.first.ownerUid, 'uid-1');
    expect(metrics.first.fillUpsLogged, 1);
  });

  test('create() three times increments counter to 3', () async {
    for (var i = 0; i < 3; i++) {
      await repo.create(
        fillUp: makeFillUp(),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
    }

    final metrics = await db.select(db.riderMetrics).get();
    expect(metrics.single.fillUpsLogged, 3);
  });

  test('create() enqueues a rider_metrics sync entry', () async {
    await repo.create(
      fillUp: makeFillUp(),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    final entries = await db.select(db.syncQueueEntries).get();
    final metricsEntry = entries.firstWhere(
      (e) => e.entityType == 'rider_metrics',
    );
    expect(metricsEntry.entityId, 'uid-1');
    expect(metricsEntry.parentPath, 'users/uid-1');
    expect(metricsEntry.syncStatus, 'pending');
  });

  test('bikeId is NOT stored on the FillUp row', () async {
    await repo.create(
      fillUp: makeFillUp(),
      bikeId: 'should-not-appear',
      ownerUid: 'uid-1',
    );

    final row = (await db.select(db.fillUps).get()).first;
    // Verify the row-level fields — none should reference the bikeId.
    expect(row.id, isNot(contains('should-not-appear')));
    // The schema has no bikeId column; this test ensures we never add one.
    final columns = db.fillUps.$columns.map((c) => c.name);
    expect(columns, isNot(contains('bike_id')));
  });

  test('create() is atomic: counter and fill_up row are committed together',
      () async {
    // Because we are using NativeDatabase.memory() and the happy path always
    // succeeds, this just confirms that after one create() both the fill_up
    // row and the rider_metrics row exist simultaneously.
    final fillUp = makeFillUp();
    await repo.create(fillUp: fillUp, bikeId: 'b', ownerUid: 'u');

    final fillUps = await db.select(db.fillUps).get();
    final metrics = await db.select(db.riderMetrics).get();
    expect(fillUps, hasLength(1));
    expect(metrics, hasLength(1));
  });
}
