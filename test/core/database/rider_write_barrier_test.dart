// T-201 Slice 2 -- D3b write-barrier: mutex, clearRiderData, and the
// account-transition critical section.
//
// No Firebase. authRepository.signOut is a closure; the dirty-state predicate
// is either the real UnresolvedCaptureRepository or a closure, depending on the
// test. Concurrency proofs use Completers to avoid timing-based flakiness.

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/auth/domain/sign_out_guard.dart';
import 'package:mainstnd/features/maintenance/data/unresolved_capture_repository.dart';

void main() {
  late AppDatabase db;
  late UnresolvedCaptureRepository captures;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    captures = UnresolvedCaptureRepository(db);
  });

  tearDown(() => db.close());

  // -----------------------------------------------------------------------
  // 1. runRiderWrite -- basic serialization
  // -----------------------------------------------------------------------

  test('runRiderWrite returns the callback result', () async {
    final int result = await db.runRiderWrite(() async => 42);
    expect(result, 42);
  });

  test('runRiderWrite serializes concurrent writes', () async {
    // Two callbacks enter. The first holds a Completer gate open.
    // The second must not start until the first releases.
    final gate = Completer<void>();
    final List<String> order = [];

    final first = db.runRiderWrite(() async {
      order.add('first-start');
      await gate.future; // hold the lock open
      order.add('first-end');
    });

    // Yield to let the first callback start and block on the gate.
    await Future<void>.delayed(Duration.zero);

    final second = db.runRiderWrite(() async {
      order.add('second-start');
      order.add('second-end');
    });

    // Now release the first.
    gate.complete();
    await Future.wait<void>([first, second]);

    expect(order, ['first-start', 'first-end', 'second-start', 'second-end']);
  });

  test('first callback completing later still blocks the second until release',
      () async {
    final gate = Completer<void>();
    bool secondStarted = false;

    final first = db.runRiderWrite(() async {
      await gate.future;
    });

    await Future<void>.delayed(Duration.zero);

    final second = db.runRiderWrite(() async {
      secondStarted = true;
    });

    // First is still held.
    expect(secondStarted, isFalse);

    gate.complete();
    await Future.wait<void>([first, second]);

    expect(secondStarted, isTrue);
  });

  test('callback exception releases the mutex so the next write proceeds',
      () async {
    // An exception in the callback must not permanently block later writers.
    await expectLater(
      db.runRiderWrite(() async => throw StateError('boom')),
      throwsStateError,
    );

    // A subsequent write must succeed.
    final int result = await db.runRiderWrite(() async => 99);
    expect(result, 99);
  });

  // -----------------------------------------------------------------------
  // 2. clearRiderData
  // -----------------------------------------------------------------------

  test('clearRiderData clears all rider-owned tables', () async {
    // Seed one row in each rider-owned table.
    final now = DateTime.now();
    await captures.create(
      brand: 'KTM',
      model: '390 Duke',
      variant: 'Standard',
      selectedYear: 2024,
    );
    await db.into(db.fillUps).insert(
      FillUpsCompanion.insert(
        id: 'aaaaaaaa-bbbb-4ccc-dddd-eeeeeeeeeeee',
        timestamp: now,
        litres: 5.0,
        odometerKm: 1000,
        updatedAt: now,
      ),
    );
    await db.into(db.syncQueueEntries).insert(
      SyncQueueEntriesCompanion.insert(
        ownerUid: 'test-uid',
        entityType: 'fill_up',
        entityId: 'aaaaaaaa-bbbb-4ccc-dddd-eeeeeeeeeeee',
        parentPath: 'users/test-uid/bikes/bike-1',
        operation: 'create',
        syncStatus: 'pending',
        createdAt: now,
      ),
    );
    await db.into(db.riderMetrics).insert(
      RiderMetricsCompanion.insert(
        ownerUid: 'test-uid',
        fillUpsLogged: const Value(3),
        updatedAt: now,
      ),
    );

    await db.runRiderWrite(() => db.clearRiderData(ownerUid: 'test-uid'));

    expect(await db.select(db.unresolvedBikeCaptures).get(), isEmpty);
    expect(await db.select(db.fillUps).get(), isEmpty);
    expect(await db.select(db.syncQueueEntries).get(), isEmpty);
    expect(await db.select(db.riderMetrics).get(), isEmpty);
  });

  test('clearRiderData leaves reference tables untouched', () async {
    // Seed reference data.
    await db.into(db.vehicles).insert(
      VehiclesCompanion.insert(
        vehicleId: 'ktm_390_duke_399',
        brand: 'KTM',
        model: '390 Duke',
        category: 'motorcycle',
        engineDisplacement: 398.63,
        fuelType: 'petrol',
        emissionStandard: 'BS6_PHASE_2',
        buildType: 'CKD',
        generation: '399cc Generation',
        productionFrom: 2024,
        market: 'India',
        status: 'current',
        verificationStatus: 'needs_review',
        source: const <String, dynamic>{'sourceType': 'owner_manual'},
        lastVerified: '2026-09-01',
      ),
    );
    // Seed one rider row so the wipe has something to do.
    await captures.create(
      brand: 'KTM',
      model: '390 Duke',
      variant: 'Standard',
      selectedYear: 2024,
    );

    await db.runRiderWrite(() => db.clearRiderData(ownerUid: 'test-uid'));

    expect(await db.select(db.unresolvedBikeCaptures).get(), isEmpty);
    expect(await db.select(db.vehicles).get(), hasLength(1));
  });

  // -----------------------------------------------------------------------
  // 3. Account-transition critical section (mirrors main.dart _signOut)
  // -----------------------------------------------------------------------

  /// Helper that runs the account-transition sequence exactly as main.dart
  /// does, returning the refusal message (or null if transition completed).
  ///
  /// T-110 Phase 2 moved the sequence itself into SignOutGuard; this helper now
  /// composes the guard the way the composition root does, so what it proves
  /// about the barrier is proved about the real transition and not a copy of it.
  Future<String?> runAccountTransition({
    required bool Function() hasDirtyState,
    required Future<void> Function() signOut,
  }) async {
    final guard = SignOutGuard(
      dirtyRiderData: () async => hasDirtyState()
          ? const RiderDirtyState(
              unresolvedCaptures: 1,
              pendingFillUps: 0,
              queuedWrites: 0,
            )
          : const RiderDirtyState(
              unresolvedCaptures: 0,
              pendingFillUps: 0,
              queuedWrites: 0,
            ),
      clearRiderData: () => db.clearRiderData(ownerUid: 'test-uid'),
      signOut: signOut,
    );
    final result = await db.runRiderWrite(guard.call);
    return result.refusal;
  }

  test('dirty account transition: refuses, does not wipe, does not sign out',
      () async {
    await captures.create(
      brand: 'Ola',
      model: 'Roadster X',
      variant: 'Standard',
      selectedYear: 2026,
    );
    int signOutCalls = 0;

    final refusal = await runAccountTransition(
      hasDirtyState: () => true,
      signOut: () async => signOutCalls++,
    );

    expect(refusal, SignOutGuard.refusalMessage);
    expect(signOutCalls, 0);
    // Rider data NOT wiped.
    expect(await db.select(db.unresolvedBikeCaptures).get(), hasLength(1));
  });

  test(
      'clean account transition: wipes rider data, preserves reference data, '
      'calls signOut', () async {
    // Seed reference data.
    await db.into(db.vehicles).insert(
      VehiclesCompanion.insert(
        vehicleId: 'ktm_390_duke_399',
        brand: 'KTM',
        model: '390 Duke',
        category: 'motorcycle',
        engineDisplacement: 398.63,
        fuelType: 'petrol',
        emissionStandard: 'BS6_PHASE_2',
        buildType: 'CKD',
        generation: '399cc Generation',
        productionFrom: 2024,
        market: 'India',
        status: 'current',
        verificationStatus: 'needs_review',
        source: const <String, dynamic>{'sourceType': 'owner_manual'},
        lastVerified: '2026-09-01',
      ),
    );
    final now = DateTime.now();
    await db.into(db.fillUps).insert(
      FillUpsCompanion.insert(
        id: 'bbbbbbbb-bbbb-4ccc-dddd-eeeeeeeeeeee',
        timestamp: now,
        litres: 5.0,
        odometerKm: 1000,
        updatedAt: now,
      ),
    );
    int signOutCalls = 0;

    final refusal = await runAccountTransition(
      hasDirtyState: () => false,
      signOut: () async => signOutCalls++,
    );

    expect(refusal, isNull);
    expect(signOutCalls, 1);
    expect(await db.select(db.fillUps).get(), isEmpty);
    expect(await db.select(db.vehicles).get(), hasLength(1));
  });

  test('signOut failure after wipe: data remains wiped, exception propagates, '
      'mutex is released', () async {
    final now = DateTime.now();
    await db.into(db.fillUps).insert(
      FillUpsCompanion.insert(
        id: 'cccccccc-bbbb-4ccc-dddd-eeeeeeeeeeee',
        timestamp: now,
        litres: 5.0,
        odometerKm: 1000,
        updatedAt: now,
      ),
    );

    await expectLater(
      db.runRiderWrite(() async {
        await db.clearRiderData(ownerUid: 'test-uid');
        throw StateError('signOut failed');
      }),
      throwsStateError,
    );

    // Data is wiped (not rolled back).
    expect(await db.select(db.fillUps).get(), isEmpty);

    // Mutex was released -- a subsequent write succeeds.
    final int result = await db.runRiderWrite(() async => 7);
    expect(result, 7);
  });

  test(
      'a rider-owned write cannot begin between dirty check and wipe '
      '(interleave prevention)', () async {
    // Sequence: transition starts, checks dirty=false, then a concurrent write
    // is submitted. Because both are serialized by runRiderWrite, the write
    // cannot begin until the transition (clearRiderData + signOut) finishes.
    final gate = Completer<void>(); // holds the transition open after dirty-check
    final List<String> order = [];

    final transition = db.runRiderWrite(() async {
      order.add('dirty-check');
      // Simulate work between dirty-check and wipe.
      await gate.future;
      order.add('clear');
      await db.clearRiderData(ownerUid: 'test-uid');
      order.add('signed-out');
    });

    await Future<void>.delayed(Duration.zero);

    final write = db.runRiderWrite(() async {
      order.add('rider-write');
    });

    // Both submitted; transition not yet past the gate.
    expect(order, ['dirty-check']);

    gate.complete();
    await Future.wait<void>([transition, write]);

    expect(
      order,
      ['dirty-check', 'clear', 'signed-out', 'rider-write'],
    );
  });

  // -----------------------------------------------------------------------
  // 2b. clearRiderData orphan preservation (fill-up sync reliability)
  // -----------------------------------------------------------------------

  Future<void> seedQueuedFillUp({
    required String ownerUid,
    required String id,
  }) async {
    final now = DateTime.now();
    await db.into(db.fillUps).insert(
          FillUpsCompanion.insert(
            id: id,
            timestamp: now,
            litres: 5.0,
            odometerKm: 1000,
            updatedAt: now,
          ),
        );
    await db.into(db.syncQueueEntries).insert(
          SyncQueueEntriesCompanion.insert(
            ownerUid: ownerUid,
            entityType: 'fill_up',
            entityId: id,
            parentPath: 'users/$ownerUid/bikes/bike-1',
            operation: 'create',
            syncStatus: 'pending',
            createdAt: now,
          ),
        );
  }

  Future<void> seedQueuedRide({
    required String ownerUid,
    required String id,
  }) async {
    final now = DateTime.now();
    await db.into(db.rides).insert(
          RidesCompanion.insert(
            id: id,
            bikeId: 'bike-1',
            status: 'finalized',
            startedAt: now,
            updatedAt: now,
          ),
        );
    await db.into(db.ridePoints).insert(
          RidePointsCompanion.insert(
            rideId: id,
            sequence: 1,
            latitude: 12.9716,
            longitude: 77.5946,
            providerTimestamp: now,
            observedAt: now,
          ),
        );
    await db.into(db.syncQueueEntries).insert(
          SyncQueueEntriesCompanion.insert(
            ownerUid: ownerUid,
            entityType: 'ride',
            entityId: id,
            parentPath: 'users/$ownerUid/bikes/bike-1',
            operation: 'create',
            syncStatus: 'pending',
            createdAt: now,
          ),
        );
  }

  Future<void> seedMetricsAndWatermark(String ownerUid) async {
    final now = DateTime.now();
    await db.into(db.riderMetrics).insert(
          RiderMetricsCompanion.insert(ownerUid: ownerUid, updatedAt: now),
        );
    await db.into(db.syncWatermarks).insert(
          SyncWatermarksCompanion.insert(
            scope: 'fillUps/$ownerUid/bike-1',
            ownerUid: ownerUid,
            bikeId: 'bike-1',
            updatedAt: now,
          ),
        );
  }

  group('clearRiderData orphan preservation', () {
    test('other-uid queue rows and their entities survive the wipe',
        () async {
      await seedQueuedFillUp(ownerUid: 'uid-A', id: 'fill-a');
      await seedQueuedFillUp(ownerUid: 'uid-B', id: 'fill-b');
      await seedQueuedRide(ownerUid: 'uid-A', id: 'ride-a');
      await seedMetricsAndWatermark('uid-A');
      await seedMetricsAndWatermark('uid-B');

      await db.runRiderWrite(() => db.clearRiderData(ownerUid: 'uid-B'));

      // uid-A queue rows survive untouched; uid-B's are gone.
      final queueOwners = await db.select(db.syncQueueEntries).get().then(
            (rows) => rows.map((r) => r.ownerUid).toList(),
          );
      expect(queueOwners, ['uid-A', 'uid-A']);
      // Referenced entities survive with them; unreferenced wipe.
      expect(
        await db.select(db.fillUps).get().then(
              (rows) => rows.map((r) => r.id).toList(),
            ),
        ['fill-a'],
      );
      expect(
        await db.select(db.rides).get().then(
              (rows) => rows.map((r) => r.id).toList(),
            ),
        ['ride-a'],
      );
      expect(
        await db.select(db.ridePoints).get().then(
              (rows) => rows.map((r) => r.rideId).toList(),
            ),
        ['ride-a'],
      );
      // Metrics and watermarks follow their owner.
      expect(
        await db.select(db.riderMetrics).get().then(
              (rows) => rows.map((r) => r.ownerUid).toList(),
            ),
        ['uid-A'],
      );
      expect(
        await db.select(db.syncWatermarks).get().then(
              (rows) => rows.map((r) => r.ownerUid).toList(),
            ),
        ['uid-A'],
      );
    });

    test('terminal other-uid rows survive like pending ones', () async {
      final now = DateTime.now();
      await db.into(db.syncQueueEntries).insert(
            SyncQueueEntriesCompanion.insert(
              ownerUid: 'uid-A',
              entityType: 'fill_up',
              entityId: 'fill-a',
              parentPath: 'users/uid-A/bikes/bike-1',
              operation: 'create',
              syncStatus: 'failed',
              createdAt: now,
            ),
          );

      await db.runRiderWrite(() => db.clearRiderData(ownerUid: 'uid-B'));

      expect(
        await db.select(db.syncQueueEntries).get().then(
              (rows) => rows.map((r) => r.ownerUid).toList(),
            ),
        ['uid-A'],
      );
    });
  });
}
