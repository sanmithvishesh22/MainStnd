// T-110 -- the account transition.
//
// The closure-based group proves the guard's own contract: ask, then either
// refuse or wipe-then-sign-out. Recorded closures are what prove the negatives
// the ticket actually cares about -- on a refusal neither the wipe nor signOut
// is invoked at all, which is stronger than asserting the session survived it.
//
// The real-database group proves the Phase 2 dirty definition against actual
// rows, including the owner isolation that only the queue table can express.

// Both `isNull` and `isNotNull` exist as Drift expression builders and as
// matchers. The matchers are what a test means by them, so Drift's are hidden.
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/sync/sync_failure.dart';
import 'package:mainstnd/features/auth/domain/sign_out_guard.dart';
import 'package:mainstnd/features/maintenance/data/unresolved_capture_repository.dart';

/// A clean device: nothing unbacked-up.
const RiderDirtyState _clean = RiderDirtyState(
  unresolvedCaptures: 0,
  pendingFillUps: 0,
  queuedWrites: 0,
);

void main() {
  group('the guard contract', () {
    test('unsynced data refuses, and neither wipe nor sign-out is called',
        () async {
      int wipeCalls = 0;
      int signOutCalls = 0;
      final guard = SignOutGuard(
        dirtyRiderData: () async => const RiderDirtyState(
          unresolvedCaptures: 0,
          pendingFillUps: 1,
          queuedWrites: 1,
        ),
        clearRiderData: () async => wipeCalls++,
        signOut: () async => signOutCalls++,
      );

      final result = await guard();
      expect(result.outcome, SignOutOutcome.refusedUnsyncedData);
      expect(result.refusal, isNotNull);
      // Still authenticated, and the data is still there, because the two
      // calls that could end either did not happen.
      expect(wipeCalls, 0);
      expect(signOutCalls, 0);
    });

    test('no unsynced data wipes then signs out, exactly once each', () async {
      final List<String> order = <String>[];
      final guard = SignOutGuard(
        dirtyRiderData: () async => _clean,
        clearRiderData: () async => order.add('wiped'),
        signOut: () async => order.add('signed out'),
      );

      final result = await guard();
      expect(result.outcome, SignOutOutcome.signedOut);
      expect(result.refusal, isNull);
      expect(order, <String>['wiped', 'signed out']);
    });

    test('the check happens before anything destructive', () async {
      final List<String> order = <String>[];
      final guard = SignOutGuard(
        dirtyRiderData: () async {
          order.add('checked');
          return _clean;
        },
        clearRiderData: () async => order.add('wiped'),
        signOut: () async => order.add('signed out'),
      );

      await guard();
      expect(order, <String>['checked', 'wiped', 'signed out']);
    });

    test('a failing wipe propagates and sign-out never happens', () async {
      int signOutCalls = 0;
      final guard = SignOutGuard(
        dirtyRiderData: () async => _clean,
        clearRiderData: () async => throw StateError('disk gone'),
        signOut: () async => signOutCalls++,
      );

      // The midway-failure guarantee: the caller must see the failure, and the
      // session must not end while the local data is in an unknown state.
      await expectLater(guard(), throwsStateError);
      expect(signOutCalls, 0);
    });

    test('a failing sign-out propagates rather than reporting success',
        () async {
      final guard = SignOutGuard(
        dirtyRiderData: () async => _clean,
        clearRiderData: () async {},
        signOut: () async => throw StateError('network gone'),
      );

      await expectLater(guard(), throwsStateError);
    });
  });

  group('the refusal names what is at risk', () {
    test('an unresolved capture alone keeps the device-verified wording', () {
      // Tickets.md records the Phase 1 device acceptance against this exact
      // string, so the capture-only case must still produce it verbatim.
      expect(
        SignOutGuard.refusalFor(const RiderDirtyState(
          unresolvedCaptures: 1,
          pendingFillUps: 0,
          queuedWrites: 0,
        )),
        SignOutGuard.refusalMessage,
      );
    });

    test('a pending fill-up is named, singular and plural', () {
      expect(
        SignOutGuard.refusalFor(const RiderDirtyState(
          unresolvedCaptures: 0,
          pendingFillUps: 1,
          queuedWrites: 0,
        )),
        contains('1 fill-up'),
      );
      expect(
        SignOutGuard.refusalFor(const RiderDirtyState(
          unresolvedCaptures: 0,
          pendingFillUps: 3,
          queuedWrites: 0,
        )),
        contains('3 fill-ups'),
      );
    });

    test('every dirty kind present is named', () {
      final String message = SignOutGuard.refusalFor(const RiderDirtyState(
        unresolvedCaptures: 1,
        pendingFillUps: 2,
        queuedWrites: 4,
      ));
      expect(message, contains('1 bike not yet matched'));
      expect(message, contains('2 fill-ups'));
      expect(message, contains('4 pending uploads'));
    });

    test('there is exactly one refusal message and it is not empty', () {
      expect(SignOutGuard.refusalMessage, isNotEmpty);
    });
  });

  // The wiring `main.dart` performs, against a real database rather than
  // closures: the guard's predicate IS AppDatabase.dirtyRiderData and the wipe
  // IS clearRiderData. Only sign-out stays a closure, because calling the real
  // one needs Firebase.
  group('wired to the real database', () {
    const String uid = 'rider-1';
    const String otherUid = 'rider-2';

    late AppDatabase db;
    late UnresolvedCaptureRepository captures;
    late int signOutCalls;
    late SignOutGuard guard;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      captures = UnresolvedCaptureRepository(db);
      signOutCalls = 0;
      guard = SignOutGuard(
        dirtyRiderData: () => db.dirtyRiderData(uid),
        clearRiderData: () => db.clearRiderData(ownerUid: uid),
        signOut: () async => signOutCalls++,
      );
    });

    tearDown(() => db.close());

    Future<void> insertFillUp({
      required String id,
      bool pendingSync = true,
    }) async {
      final DateTime now = DateTime.now();
      await db.into(db.fillUps).insert(
        FillUpsCompanion.insert(
          id: id,
          timestamp: now,
          litres: 5.0,
          odometerKm: 1000,
          updatedAt: now,
          pendingSync: Value(pendingSync),
        ),
      );
    }

    Future<void> insertQueueEntry({
      required String ownerUid,
      String syncStatus = 'pending',
      SyncFailureCode? failureCode,
    }) async {
      await db.into(db.syncQueueEntries).insert(
        SyncQueueEntriesCompanion.insert(
          ownerUid: ownerUid,
          entityType: 'fill_up',
          entityId: 'entity-1',
          parentPath: 'users/$ownerUid/bikes/bike-1',
          operation: 'create',
          syncStatus: syncStatus,
          failureCode: Value(failureCode),
          createdAt: DateTime.now(),
        ),
      );
    }

    Future<void> seedReferenceData() async {
      await db.into(db.vehicles).insert(
        VehiclesCompanion.insert(
          vehicleId: 'ktm_390_duke_399',
          brand: 'KTM',
          model: '390 Duke',
          variant: const Value('Standard'),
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
          lastVerified: '2026-08-16',
        ),
      );
      await db.into(db.serviceIntervalRules).insert(
        ServiceIntervalRulesCompanion.insert(
          vehicleId: 'ktm_390_duke_399',
          costTier: 'premium',
          serviceSchedule: const <dynamic>[],
          source: const <String, dynamic>{'sourceType': 'owner_manual'},
          lastVerified: '2026-08-16',
        ),
      );
    }

    test('an empty device is clean and signs out', () async {
      expect((await db.dirtyRiderData(uid)).isDirty, isFalse);
      final result = await guard();
      expect(result.outcome, SignOutOutcome.signedOut);
      expect(signOutCalls, 1);
    });

    test('a pending fill-up refuses and survives the attempt', () async {
      await insertFillUp(id: 'aaaaaaaa-bbbb-4ccc-dddd-eeeeeeeeeeee');

      final result = await guard();
      expect(result.outcome, SignOutOutcome.refusedUnsyncedData);
      expect(result.refusal, contains('1 fill-up'));
      expect(signOutCalls, 0);
      expect(await db.select(db.fillUps).get(), hasLength(1));
    });

    test('a synced fill-up with no queue entry does not block sign-out',
        () async {
      // pendingSync cleared and the queue entry deleted is exactly what a
      // successful push leaves behind. That row is backed up, not dirty.
      await insertFillUp(
        id: 'aaaaaaaa-bbbb-4ccc-dddd-eeeeeeeeeeee',
        pendingSync: false,
      );

      final result = await guard();
      expect(result.outcome, SignOutOutcome.signedOut);
      expect(signOutCalls, 1);
    });

    test('a pending queue entry for this rider refuses', () async {
      await insertQueueEntry(ownerUid: uid);

      final result = await guard();
      expect(result.outcome, SignOutOutcome.refusedUnsyncedData);
      expect(result.refusal, contains('1 pending upload'));
      expect(signOutCalls, 0);
      expect(await db.select(db.syncQueueEntries).get(), hasLength(1));
    });

    test('a terminally failed queue entry still refuses', () async {
      // 'failed' is terminal for the processor (T-203 D6) but it is still a
      // write that never reached the server, so wiping it would destroy data.
      await insertQueueEntry(
        ownerUid: uid,
        syncStatus: 'failed',
        failureCode: SyncFailureCode.permissionDenied,
      );

      final result = await guard();
      expect(result.outcome, SignOutOutcome.refusedUnsyncedData);
      expect(signOutCalls, 0);
    });

    test("another rider's queue entry does not make this rider dirty",
        () async {
      await insertQueueEntry(ownerUid: otherUid);

      expect((await db.dirtyRiderData(uid)).queuedWrites, 0);
      final result = await guard();
      expect(result.outcome, SignOutOutcome.signedOut);
      expect(signOutCalls, 1);
    });

    test('a real unresolved capture refuses and survives the attempt',
        () async {
      final int id = await captures.create(
        brand: 'Ola',
        model: 'Roadster X',
        variant: 'Standard',
        selectedYear: 2026,
      );

      final result = await guard();
      expect(result.outcome, SignOutOutcome.refusedUnsyncedData);
      // Phase 1's wording, unchanged, because a capture is the only dirty kind.
      expect(result.refusal, SignOutGuard.refusalMessage);
      expect(signOutCalls, 0);

      // Not deleted, not mutated, not resolved.
      final UnresolvedBikeCaptureRow row = (await captures.find(id))!;
      expect(row.status, captureStatusUnresolved);
      expect(row.brand, 'Ola');
      expect(row.vehicleId, isNull);
      expect(row.resolvedAt, isNull);
      expect(await captures.all(), hasLength(1));
    });

    test('a resolved capture does not block sign-out', () async {
      // The Phase 1 device acceptance recorded in Tickets.md: once the capture
      // resolved, sign-out succeeded. A resolved capture is ordinary rider data.
      await seedReferenceData();
      final int id = await captures.create(
        brand: 'KTM',
        model: '390 Duke',
        variant: 'Standard',
        selectedYear: 2024,
      );
      await captures.markResolved(
        captureId: id,
        vehicleId: 'ktm_390_duke_399',
        resolvedAt: DateTime.now(),
      );

      final result = await guard();
      expect(result.outcome, SignOutOutcome.signedOut);
      expect(signOutCalls, 1);
    });

    test('a clean sign-out clears rider data but not reference data', () async {
      await seedReferenceData();
      await insertFillUp(
        id: 'aaaaaaaa-bbbb-4ccc-dddd-eeeeeeeeeeee',
        pendingSync: false,
      );
      await db.into(db.riderMetrics).insert(
        RiderMetricsCompanion.insert(
          ownerUid: uid,
          fillUpsLogged: const Value(3),
          updatedAt: DateTime.now(),
        ),
      );

      expect((await guard()).outcome, SignOutOutcome.signedOut);

      expect(await db.select(db.fillUps).get(), isEmpty);
      expect(await db.select(db.riderMetrics).get(), isEmpty);
      expect(await db.select(db.vehicles).get(), hasLength(1));
      expect(await db.select(db.serviceIntervalRules).get(), hasLength(1));
    });

    test('reference data survives a refused sign-out', () async {
      await seedReferenceData();
      await insertFillUp(id: 'aaaaaaaa-bbbb-4ccc-dddd-eeeeeeeeeeee');

      expect((await guard()).outcome, SignOutOutcome.refusedUnsyncedData);

      expect(await db.select(db.vehicles).get(), hasLength(1));
      expect(await db.select(db.serviceIntervalRules).get(), hasLength(1));
    });

    test('a surviving metrics row alone does not block sign-out', () async {
      // riderMetrics has no dirty flag: its unsynced state is the queue entry.
      // If row existence counted, sign-out would be blocked forever after the
      // first fill-up ever synced.
      await db.into(db.riderMetrics).insert(
        RiderMetricsCompanion.insert(
          ownerUid: uid,
          fillUpsLogged: const Value(3),
          updatedAt: DateTime.now(),
        ),
      );

      expect((await db.dirtyRiderData(uid)).isDirty, isFalse);
      expect((await guard()).outcome, SignOutOutcome.signedOut);
    });

    test('the dirty check is a read -- asking changes nothing', () async {
      await insertFillUp(id: 'aaaaaaaa-bbbb-4ccc-dddd-eeeeeeeeeeee');
      await insertQueueEntry(ownerUid: uid);
      await captures.create(
        brand: 'Ola',
        model: 'Roadster X',
        variant: 'Standard',
        selectedYear: 2026,
      );

      final RiderDirtyState first = await db.dirtyRiderData(uid);
      final RiderDirtyState second = await db.dirtyRiderData(uid);
      expect(first.pendingFillUps, second.pendingFillUps);
      expect(first.queuedWrites, second.queuedWrites);
      expect(first.unresolvedCaptures, second.unresolvedCaptures);
      expect(await db.select(db.fillUps).get(), hasLength(1));
      expect(await db.select(db.syncQueueEntries).get(), hasLength(1));
      expect(await captures.all(), hasLength(1));
    });

    // D3b: the transition runs inside exactly one acquisition. A second
    // rider-owned write submitted while it is held cannot interleave, and the
    // guard itself must not acquire -- if it did, this would deadlock.
    test('the transition runs under one acquisition and does not re-acquire',
        () async {
      final List<String> order = <String>[];
      final transition = db.runRiderWrite(() async {
        order.add('transition-start');
        await guard();
        order.add('transition-end');
      });

      await Future<void>.delayed(Duration.zero);
      final write = db.runRiderWrite(() async => order.add('rider-write'));

      await Future.wait<void>([transition, write]);
      expect(
        order,
        <String>['transition-start', 'transition-end', 'rider-write'],
      );
      expect(signOutCalls, 1);
    }, timeout: const Timeout(Duration(seconds: 10)));
  });
}
