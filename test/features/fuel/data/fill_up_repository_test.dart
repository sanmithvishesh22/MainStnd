// T-201 Slice 3 — FillUpRepository tests.
//
// All tests use an in-memory Drift database; no Firestore, no network.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/sync/sync_failure.dart';
import 'package:mainstnd/core/sync/sync_queue_repository.dart';
import 'package:mainstnd/features/fuel/data/fill_up_repository.dart';
import 'package:mainstnd/features/fuel/domain/mileage_calculator.dart';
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

  test('create() three times increments counter to 3 and coalesces the queue',
      () async {
    for (var i = 0; i < 3; i++) {
      await repo.create(
        fillUp: makeFillUp(),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
    }

    final metrics = await db.select(db.riderMetrics).get();
    expect(metrics, hasLength(1));
    expect(metrics.single.fillUpsLogged, 3);

    // The delete-then-insert in create() must leave exactly ONE rider_metrics
    // entry: the queue carries the latest counter snapshot, not one entry per
    // fill-up. The three fill_up entries are untouched by that coalescing.
    final entries = await db.select(db.syncQueueEntries).get();
    expect(entries.where((e) => e.entityType == 'fill_up'), hasLength(3));
    final metricsEntries =
        entries.where((e) => e.entityType == 'rider_metrics').toList();
    expect(metricsEntries, hasLength(1));

    final metricsEntry = metricsEntries.single;
    expect(metricsEntry.ownerUid, 'uid-1');
    expect(metricsEntry.entityId, 'uid-1');
    expect(metricsEntry.entityType, 'rider_metrics');
    expect(metricsEntry.operation, 'create');
    expect(metricsEntry.syncStatus, 'pending');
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

  test('bikeId IS stored on the FillUp row (T-304 Slice 1, T-304 D1)',
      () async {
    // Supersedes the v6-era 'bikeId is NOT stored' proof that stood here:
    // T-304 Slice 1 amends D-S3-1/A, and locked T-304 D1 requires local
    // attribution so rows stay attributable after their queue entry drains.
    await repo.create(
      fillUp: makeFillUp(),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    final row = (await db.select(db.fillUps).get()).first;
    expect(row.bikeId, 'bike-1');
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

  // ---------------------------------------------------------------------------
  // T-202 odometer validation
  // ---------------------------------------------------------------------------

  FillUp makeAt({
    required int odometerKm,
    required DateTime timestamp,
    bool odometerWasReset = false,
    bool isFullTank = true,
    double litres = 10.0,
  }) =>
      FillUp(
        id: const Uuid().v4(),
        timestamp: timestamp,
        litres: litres,
        odometerKm: odometerKm,
        isFullTank: isFullTank,
        odometerWasReset: odometerWasReset,
      );

  group('T-202 odometer validation', () {
    final t0 = DateTime(2026, 9, 1, 8);
    final t1 = DateTime(2026, 9, 2, 8);

    test('increasing odometer reading is accepted', () async {
      await repo.create(
          fillUp: makeAt(odometerKm: 10000, timestamp: t0),
          bikeId: 'b',
          ownerUid: 'u');
      await repo.create(
          fillUp: makeAt(odometerKm: 10300, timestamp: t1),
          bikeId: 'b',
          ownerUid: 'u');
      expect(await db.select(db.fillUps).get(), hasLength(2));
    });

    test('first fill-up is accepted (no previous to compare)', () async {
      await repo.create(
          fillUp: makeAt(odometerKm: 500, timestamp: t0),
          bikeId: 'b',
          ownerUid: 'u');
      expect(await db.select(db.fillUps).get(), hasLength(1));
    });

    test('equal odometer reading is accepted (not a decrease)', () async {
      await repo.create(
          fillUp: makeAt(odometerKm: 10000, timestamp: t0),
          bikeId: 'b',
          ownerUid: 'u');
      await repo.create(
          fillUp: makeAt(odometerKm: 10000, timestamp: t1),
          bikeId: 'b',
          ownerUid: 'u');
      expect(await db.select(db.fillUps).get(), hasLength(2));
    });

    test('decreasing odometer reading is rejected before store', () async {
      await repo.create(
          fillUp: makeAt(odometerKm: 12500, timestamp: t0),
          bikeId: 'b',
          ownerUid: 'u');
      await expectLater(
        repo.create(
            fillUp: makeAt(odometerKm: 12000, timestamp: t1),
            bikeId: 'b',
            ownerUid: 'u'),
        throwsA(isA<OdometerDecreasedException>()),
      );
    });

    test('rejection message names the previous reading', () async {
      await repo.create(
          fillUp: makeAt(odometerKm: 12500, timestamp: t0),
          bikeId: 'b',
          ownerUid: 'u');
      try {
        await repo.create(
            fillUp: makeAt(odometerKm: 12000, timestamp: t1),
            bikeId: 'b',
            ownerUid: 'u');
        fail('expected OdometerDecreasedException');
      } on OdometerDecreasedException catch (e) {
        expect(e.previousOdometerKm, 12500);
        expect(e.toString(), contains('12500'));
      }
    });

    test(
        'rejected write leaves no row, no new queue entry, no counter change',
        () async {
      await repo.create(
          fillUp: makeAt(odometerKm: 12500, timestamp: t0),
          bikeId: 'b',
          ownerUid: 'u');
      final queueBefore = await db.select(db.syncQueueEntries).get();

      await expectLater(
        repo.create(
            fillUp: makeAt(odometerKm: 9000, timestamp: t1),
            bikeId: 'b',
            ownerUid: 'u'),
        throwsA(isA<OdometerDecreasedException>()),
      );

      expect(await db.select(db.fillUps).get(), hasLength(1));
      expect(
          (await db.select(db.riderMetrics).get()).single.fillUpsLogged, 1);
      expect(await db.select(db.syncQueueEntries).get(),
          hasLength(queueBefore.length));
    });

    test('explicit reset accepts a lower reading and starts a new series',
        () async {
      await repo.create(
          fillUp: makeAt(odometerKm: 12500, timestamp: t0),
          bikeId: 'b',
          ownerUid: 'u');
      await repo.create(
        fillUp: makeAt(
            odometerKm: 5, timestamp: t1, odometerWasReset: true),
        bikeId: 'b',
        ownerUid: 'u',
      );
      expect(await db.select(db.fillUps).get(), hasLength(2));
    });

    test('reset flag persists to the row', () async {
      await repo.create(
        fillUp: makeAt(
            odometerKm: 100, timestamp: t0, odometerWasReset: true),
        bikeId: 'b',
        ownerUid: 'u',
      );
      expect(
          (await db.select(db.fillUps).get()).single.odometerWasReset,
          isTrue);
    });

    test('reset flag defaults to false', () async {
      await repo.create(
          fillUp: makeAt(odometerKm: 100, timestamp: t0),
          bikeId: 'b',
          ownerUid: 'u');
      expect(
          (await db.select(db.fillUps).get()).single.odometerWasReset,
          isFalse);
    });

    test('schema exposes odometer_was_reset with DB default false', () async {
      final columns = db.fillUps.$columns.map((c) => c.name);
      expect(columns, contains('odometer_was_reset'));
      // Insert a raw companion omitting the column -> DB default applies.
      await db.into(db.fillUps).insert(
        FillUpsCompanion.insert(
          id: 'x',
          timestamp: DateTime(2026, 9, 1),
          litres: 5.0,
          odometerKm: 1,
          updatedAt: DateTime(2026, 9, 1),
        ),
      );
      final row = (await (db.select(db.fillUps)
                ..where((t) => t.id.equals('x')))
              .get())
          .single;
      expect(row.odometerWasReset, isFalse);
    });
  });

  // ---------------------------------------------------------------------------
  // T-201 D4 — onSyncEnqueued fires once per successful create (trigger 1).
  //
  // The callback is the seam SyncTrigger.requestDrain plugs into. Here we inject
  // a plain counter, so the repository is exercised with no Riverpod and no sync
  // coordinator — proving the write path stays independent of the drain machinery.
  // ---------------------------------------------------------------------------
  group('T-201 onSyncEnqueued drain trigger', () {
    test('a successful create fires the callback exactly once', () async {
      var calls = 0;
      final r = FillUpRepository(db, onSyncEnqueued: () => calls++);
      await r.create(fillUp: makeFillUp(), bikeId: 'b', ownerUid: 'u');
      expect(calls, 1);
    });

    test('one create fires the callback once despite two queue entries',
        () async {
      var calls = 0;
      final r = FillUpRepository(db, onSyncEnqueued: () => calls++);
      await r.create(fillUp: makeFillUp(), bikeId: 'b', ownerUid: 'u');

      // The write enqueues two rows (fill_up + rider_metrics) but must request
      // only ONE drain: the trigger is per-create, not per-queue-entry.
      expect(await db.select(db.syncQueueEntries).get(), hasLength(2));
      expect(calls, 1);
    });

    test('a rejected decreasing-odometer create never fires the callback',
        () async {
      var calls = 0;
      final r = FillUpRepository(db, onSyncEnqueued: () => calls++);
      await r.create(
          fillUp: makeAt(odometerKm: 12500, timestamp: DateTime(2026, 9, 1)),
          bikeId: 'b',
          ownerUid: 'u');
      calls = 0; // isolate the rejected call from the seeding one

      await expectLater(
        r.create(
            fillUp: makeAt(odometerKm: 9000, timestamp: DateTime(2026, 9, 2)),
            bikeId: 'b',
            ownerUid: 'u'),
        throwsA(isA<OdometerDecreasedException>()),
      );
      expect(calls, 0); // rolled back before commit -> no drain requested
    });

    test('a transaction failure never fires the callback', () async {
      var calls = 0;
      final r = FillUpRepository(db, onSyncEnqueued: () => calls++);
      final fillUp = makeFillUp(id: 'dup');
      await r.create(fillUp: fillUp, bikeId: 'b', ownerUid: 'u');
      calls = 0;

      // Re-inserting the same primary key throws inside the transaction — a real
      // commit failure, distinct from the odometer guard. Equal odometer passes
      // validation, so what fails is the duplicate-id insert, not the guard.
      await expectLater(
        r.create(fillUp: fillUp, bikeId: 'b', ownerUid: 'u'),
        throwsA(anything),
      );
      expect(calls, 0); // transaction rolled back -> no drain requested
    });

    test('the callback is optional: a create with no callback still commits',
        () async {
      // Guards the processor/test construction sites that build the repo with no
      // callback — the write path must never depend on the trigger being wired.
      final r = FillUpRepository(db);
      await r.create(fillUp: makeFillUp(), bikeId: 'b', ownerUid: 'u');
      expect(await db.select(db.fillUps).get(), hasLength(1));
    });

    test('a successful create still writes row + counter + two queue entries',
        () async {
      // The atomic behaviour is unchanged by the added callback: same row, same
      // counter, same two queue entries as before the trigger existed.
      var calls = 0;
      final r = FillUpRepository(db, onSyncEnqueued: () => calls++);
      await r.create(fillUp: makeFillUp(), bikeId: 'bike-9', ownerUid: 'u');

      expect(await db.select(db.fillUps).get(), hasLength(1));
      expect((await db.select(db.riderMetrics).get()).single.fillUpsLogged, 1);
      final entries = await db.select(db.syncQueueEntries).get();
      expect(entries.where((e) => e.entityType == 'fill_up'), hasLength(1));
      expect(
          entries.where((e) => e.entityType == 'rider_metrics'), hasLength(1));
      expect(calls, 1);
    });
  });

  // ---------------------------------------------------------------------------
  // T-201 D10 (WP3) — rider_metrics coalescing preserves terminal failures.
  //
  // Coalescing deletes PENDING rider_metrics entries only. A terminal 'failed'
  // entry is a permanent rejection the rider has not yet seen (T-203 D6);
  // it must survive a later create(), keep its failureCode, and stay counted by
  // SyncQueueRepository.failedCount. The new metric state is a new operation and
  // gets its own pending entry. No processor/schema/Firebase change is involved.
  // ---------------------------------------------------------------------------
  group('T-201 D10 rider_metrics coalescing preserves terminal failures', () {
    Future<int> seedTerminalMetricsFailure(String ownerUid) {
      return db.into(db.syncQueueEntries).insert(
            SyncQueueEntriesCompanion.insert(
              ownerUid: ownerUid,
              entityType: 'rider_metrics',
              entityId: ownerUid,
              parentPath: 'users/$ownerUid',
              operation: 'create',
              syncStatus: 'failed',
              retryCount: const Value(1),
              failureCode: const Value(SyncFailureCode.permissionDenied),
              errorReason: const Value(
                'SyncFailure(permissionDenied): '
                'cloud_firestore/permission-denied',
              ),
              createdAt: DateTime(2026, 9, 8, 9),
              lastAttemptedAt: Value(DateTime(2026, 9, 8, 9)),
            ),
          );
    }

    test(
        'a terminal failed metrics entry survives create() with its failure '
        'intact and is still counted by failedCount', () async {
      await seedTerminalMetricsFailure('uid-1');

      await repo.create(
        fillUp: makeFillUp(),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );

      final metricsEntries = (await db.select(db.syncQueueEntries).get())
          .where((e) => e.entityType == 'rider_metrics')
          .toList();

      // The original terminal failure is preserved verbatim.
      final failed =
          metricsEntries.where((e) => e.syncStatus == 'failed').toList();
      expect(failed, hasLength(1));
      expect(failed.single.failureCode, SyncFailureCode.permissionDenied);
      expect(failed.single.syncStatus, 'failed');
      expect(failed.single.retryCount, 1);
      expect(failed.single.errorReason, isNotNull);

      // The new metric state is a new pending operation.
      final pending =
          metricsEntries.where((e) => e.syncStatus == 'pending').toList();
      expect(pending, hasLength(1));
      expect(pending.single.entityId, 'uid-1');
      expect(pending.single.operation, 'create');

      // failedCount still surfaces the surviving terminal failure.
      final count = await SyncQueueRepository(db).failedCount('uid-1').first;
      expect(count, 1);
    });

    test(
        'pending rider_metrics entries still coalesce to exactly one pending '
        'entry', () async {
      await repo.create(
        fillUp: makeFillUp(),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
      await repo.create(
        fillUp: makeFillUp(),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );

      final metricsEntries = (await db.select(db.syncQueueEntries).get())
          .where((e) => e.entityType == 'rider_metrics')
          .toList();
      expect(metricsEntries, hasLength(1));
      expect(metricsEntries.single.syncStatus, 'pending');
    });

    test(
        'a terminal failure is not auto-retried: repeated creates leave it '
        'failed and untouched', () async {
      await seedTerminalMetricsFailure('uid-1');

      await repo.create(
        fillUp: makeFillUp(),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
      await repo.create(
        fillUp: makeFillUp(),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );

      final failed = (await db.select(db.syncQueueEntries).get())
          .where(
            (e) => e.entityType == 'rider_metrics' && e.syncStatus == 'failed',
          )
          .toList();
      expect(failed, hasLength(1));
      expect(failed.single.retryCount, 1); // never re-attempted

      // Exactly one pending operation for the current metric snapshot.
      final pending = (await db.select(db.syncQueueEntries).get())
          .where(
            (e) => e.entityType == 'rider_metrics' && e.syncStatus == 'pending',
          )
          .toList();
      expect(pending, hasLength(1));
    });

    test(
        'fill_up queue entries and the atomic write are unaffected by metrics '
        'coalescing', () async {
      await seedTerminalMetricsFailure('uid-1');

      await repo.create(
        fillUp: makeFillUp(),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
      await repo.create(
        fillUp: makeFillUp(),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );

      final entries = await db.select(db.syncQueueEntries).get();
      expect(entries.where((e) => e.entityType == 'fill_up'), hasLength(2));

      // The atomic transaction still commits row + counter together.
      expect(await db.select(db.fillUps).get(), hasLength(2));
      expect(
          (await db.select(db.riderMetrics).get()).single.fillUpsLogged, 2);
    });
  });

  // ---------------------------------------------------------------------------
  // T-304 Slice 1 — local bike attribution (T-304 D1, D4)
  // ---------------------------------------------------------------------------

  group('T-304 Slice 1 — local bike attribution', () {
    test('reconstruction preserves bikeId on the domain object', () async {
      await repo.create(
        fillUp: makeFillUp(),
        bikeId: 'bike-7',
        ownerUid: 'uid-1',
      );

      final fillUps = await repo.readAllByTimestamp();
      expect(fillUps, hasLength(1));
      expect(fillUps.single.bikeId, 'bike-7');
    });

    test('readByBike returns only rows for that bike', () async {
      await repo.create(
        fillUp: makeFillUp(),
        bikeId: 'bike-A',
        ownerUid: 'uid-1',
      );
      await repo.create(
        // Increasing odometer so the (still global, Slice 2) T-202
        // validation accepts the second write.
        fillUp: makeFillUp().copyWith(odometerKm: 5100),
        bikeId: 'bike-B',
        ownerUid: 'uid-1',
      );

      final a = await repo.readByBike('bike-A');
      expect(a, hasLength(1));
      expect(a.single.bikeId, 'bike-A');

      final b = await repo.readByBike('bike-B');
      expect(b, hasLength(1));
      expect(b.single.bikeId, 'bike-B');

      expect(await repo.readByBike('bike-unknown'), isEmpty);
    });

    test('pre-v7 rows with NULL bikeId are unattributed, never fabricated',
        () async {
      // A historical row as the v6 → v7 migration leaves it: present, with
      // no bike attribution (T-304 D1).
      await db.into(db.fillUps).insert(
            FillUpsCompanion.insert(
              id: const Uuid().v4(),
              timestamp: DateTime(2026, 9, 1, 10),
              litres: 8.0,
              odometerKm: 4000,
              updatedAt: DateTime(2026, 9, 1, 10),
            ),
          );

      final all = await repo.readAllByTimestamp();
      expect(all, hasLength(1));
      expect(all.single.bikeId, isNull);

      // Unknown history is excluded from bike-scoped reads, not assigned.
      expect(await repo.readByBike('bike-1'), isEmpty);
    });

    test('queue parentPath remains bike-scoped and unchanged', () async {
      await repo.create(
        fillUp: makeFillUp(),
        bikeId: 'bike-42',
        ownerUid: 'uid-1',
      );

      final entries = await db.select(db.syncQueueEntries).get();
      final fillUpEntry = entries.firstWhere((e) => e.entityType == 'fill_up');
      expect(fillUpEntry.parentPath, 'users/uid-1/bikes/bike-42');
    });
  });

  // ---------------------------------------------------------------------------
  // T-304 Slice 2 — per-bike odometer validation and mileage isolation
  // ---------------------------------------------------------------------------

  group('T-304 Slice 2 — per-bike odometer validation', () {
    final t0 = DateTime(2026, 9, 1, 8);
    final t1 = DateTime(2026, 9, 2, 8);

    test('B fill-up accepted below A odometer (negative proof)', () async {
      // A has a high odometer. B has a lower one. Per-bike scoping means B's
      // first fill-up is accepted (no B previous), despite the global minimum.
      await repo.create(
        fillUp: makeAt(odometerKm: 30000, timestamp: t0),
        bikeId: 'A',
        ownerUid: 'u',
      );
      await repo.create(
        fillUp: makeAt(odometerKm: 5000, timestamp: t1),
        bikeId: 'B',
        ownerUid: 'u',
      );
      final rows = await db.select(db.fillUps).get();
      expect(rows, hasLength(2));
    });

    test('same-bike decreasing odometer still rejected', () async {
      await repo.create(
        fillUp: makeAt(odometerKm: 10000, timestamp: t0),
        bikeId: 'A',
        ownerUid: 'u',
      );
      await expectLater(
        repo.create(
          fillUp: makeAt(odometerKm: 9000, timestamp: t1),
          bikeId: 'A',
          ownerUid: 'u',
        ),
        throwsA(isA<OdometerDecreasedException>()),
      );
    });

    test('same-bike equal odometer still accepted', () async {
      await repo.create(
        fillUp: makeAt(odometerKm: 10000, timestamp: t0),
        bikeId: 'A',
        ownerUid: 'u',
      );
      await repo.create(
        fillUp: makeAt(odometerKm: 10000, timestamp: t1),
        bikeId: 'A',
        ownerUid: 'u',
      );
      expect(await db.select(db.fillUps).get(), hasLength(2));
    });

    test('reset on A accepted, B series unaffected', () async {
      await repo.create(
        fillUp: makeAt(odometerKm: 12000, timestamp: t0),
        bikeId: 'A',
        ownerUid: 'u',
      );
      await repo.create(
        fillUp: makeAt(odometerKm: 8000, timestamp: t1),
        bikeId: 'B',
        ownerUid: 'u',
      );
      // A reset to a lower reading: accepted because reset flag is set.
      await repo.create(
        fillUp: makeAt(
          odometerKm: 1000,
          timestamp: t1.add(const Duration(hours: 1)),
          odometerWasReset: true,
        ),
        bikeId: 'A',
        ownerUid: 'u',
      );
      // B can still add a fill-up without A's reset affecting it.
      await repo.create(
        fillUp: makeAt(
          odometerKm: 8500,
          timestamp: t1.add(const Duration(hours: 2)),
        ),
        bikeId: 'B',
        ownerUid: 'u',
      );
      expect(await db.select(db.fillUps).get(), hasLength(4));
    });

    test('NULL legacy row does not gate a bike first fill-up', () async {
      // Pre-v7 row with NULL bikeId.
      await db.into(db.fillUps).insert(
            FillUpsCompanion.insert(
              id: const Uuid().v4(),
              timestamp: DateTime(2026, 9, 1, 8),
              litres: 8.0,
              odometerKm: 500,
              updatedAt: DateTime(2026, 9, 1, 8),
            ),
          );

      // A's first fill-up is accepted despite the NULL row at 500 km.
      await repo.create(
        fillUp: makeAt(odometerKm: 30000, timestamp: DateTime(2026, 9, 2, 8)),
        bikeId: 'A',
        ownerUid: 'u',
      );
      final rows = await db.select(db.fillUps).get();
      expect(rows, hasLength(2));
    });
  });

  group('T-304 Slice 2 — per-bike mileage isolation', () {
    test('readByBike excludes other bikes fill-ups from mileage input', () async {
      // A: 10000 (10 L) -> 10300 => 300 / 10 = 30.0 km/L (previous fuel).
      // B: 5000 (20 L) -> 5200 => 200 / 20 = 10.0 km/L (previous fuel).
      // Closing entries' litres are fuel for the next interval, hence
      // irrelevant here (set distinct to lock previous-litres semantics).
      // Interleaved timestamps to prove the ordering is per-bike.
      await repo.create(
        fillUp: makeAt(
            odometerKm: 10000,
            timestamp: DateTime(2026, 9, 1, 8),
            litres: 10),
        bikeId: 'A',
        ownerUid: 'u',
      );
      await repo.create(
        fillUp: makeAt(
            odometerKm: 5000,
            timestamp: DateTime(2026, 9, 1, 9),
            litres: 20),
        bikeId: 'B',
        ownerUid: 'u',
      );
      await repo.create(
        fillUp: makeAt(odometerKm: 5200, timestamp: DateTime(2026, 9, 2, 8), litres: 99),
        bikeId: 'B',
        ownerUid: 'u',
      );
      await repo.create(
        fillUp: makeAt(odometerKm: 10300, timestamp: DateTime(2026, 9, 2, 9), litres: 99),
        bikeId: 'A',
        ownerUid: 'u',
      );

      final aFills = await repo.readByBike('A');
      final bFills = await repo.readByBike('B');
      expect(aFills, hasLength(2));
      expect(bFills, hasLength(2));

      const calc = MileageCalculator();
      expect(calc.latestKmPerLitre(aFills), 30.0);
      expect(calc.latestKmPerLitre(bFills), 10.0);
    });
  });

  // ---------------------------------------------------------------------------
  // Odometer synchronization seam — onFillUpCommitted fires once per
  // successful create with the saved reading, so the composition root can
  // reconcile the fill-up's bike odometer (Firestore). Same callback
  // mechanics as onSyncEnqueued: plain Dart seam, no Riverpod, no network.
  // The max-greater/equal/lower decision itself lives in
  // shouldSyncOdometer (tested in test/core/bikes/bike_repository_test.dart);
  // here we prove the seam delivers the right facts, exactly once, only on
  // commit, and attributed to the fill-up's own bike.
  // ---------------------------------------------------------------------------
  group('odometer sync seam (onFillUpCommitted)', () {
    test('a successful create fires once with owner, bike, and odometer',
        () async {
      final calls = <({String ownerUid, String bikeId, int odometerKm})>[];
      final r = FillUpRepository(
        db,
        onFillUpCommitted: ({
          required ownerUid,
          required bikeId,
          required odometerKm,
        }) async {
          calls.add(
            (ownerUid: ownerUid, bikeId: bikeId, odometerKm: odometerKm),
          );
        },
      );
      await r.create(
        fillUp: makeAt(odometerKm: 56000, timestamp: DateTime(2026, 9, 27)),
        bikeId: 'bike-A',
        ownerUid: 'uid-1',
      );
      expect(calls, hasLength(1));
      expect(calls.single.ownerUid, 'uid-1');
      expect(calls.single.bikeId, 'bike-A');
      expect(calls.single.odometerKm, 56000);
    });

    test('a rejected decreasing-odometer create never fires the seam',
        () async {
      var calls = 0;
      final r = FillUpRepository(
        db,
        onFillUpCommitted: ({
          required ownerUid,
          required bikeId,
          required int odometerKm,
        }) async {
          calls++;
        },
      );
      await r.create(
        fillUp: makeAt(odometerKm: 15230, timestamp: DateTime(2026, 9, 1)),
        bikeId: 'bike-A',
        ownerUid: 'uid-1',
      );
      calls = 0; // isolate the rejected call from the seeding one

      await expectLater(
        r.create(
          fillUp: makeAt(odometerKm: 9000, timestamp: DateTime(2026, 9, 2)),
          bikeId: 'bike-A',
          ownerUid: 'uid-1',
        ),
        throwsA(isA<OdometerDecreasedException>()),
      );
      expect(calls, 0); // rolled back before commit -> no sync requested
    });

    test('two bikes stay attributed: each create carries its own bike',
        () async {
      final seen = <String, int>{};
      final r = FillUpRepository(
        db,
        onFillUpCommitted: ({
          required ownerUid,
          required bikeId,
          required int odometerKm,
        }) async {
          seen[bikeId] = odometerKm;
        },
      );
      await r.create(
        fillUp: makeAt(odometerKm: 56000, timestamp: DateTime(2026, 9, 27)),
        bikeId: 'bike-A',
        ownerUid: 'uid-1',
      );
      await r.create(
        fillUp: makeAt(odometerKm: 40000, timestamp: DateTime(2026, 9, 27)),
        bikeId: 'bike-B',
        ownerUid: 'uid-1',
      );
      // Each invocation carries its own fill-up's bike: syncing A must
      // never touch B.
      expect(seen, {'bike-A': 56000, 'bike-B': 40000});
    });

    test('null seam keeps historical behavior (existing tests cover the rest)',
        () async {
      // FillUpRepository(db) with no callbacks: commits fine, fires nothing.
      await repo.create(
        fillUp: makeAt(odometerKm: 56000, timestamp: DateTime(2026, 9, 27)),
        bikeId: 'bike-A',
        ownerUid: 'uid-1',
      );
      expect(await db.select(db.fillUps).get(), hasLength(1));
    });
  });
}
