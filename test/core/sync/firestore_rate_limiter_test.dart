// Defense-in-depth Firestore rate limiter tests.
//
// Pure unit tests with a fake clock: no Firestore, no network, no widgets.
// The limiter is a predicate with scoped counters — denial must never
// mutate data, drop queue entries, or affect listeners (it has no path to
// any of those by construction; the queue-retention test pins that).

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/sync/firestore_rate_limiter.dart';
import 'package:mainstnd/core/sync/sync_queue_processor.dart';
import 'package:mainstnd/features/fuel/data/fill_up_repository.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';
import 'package:uuid/uuid.dart';

void main() {
  late DateTime now;
  late FirestoreRateLimiter limiter;

  setUp(() {
    now = DateTime(2026, 10, 4, 12);
    limiter = FirestoreRateLimiter(now: () => now);
  });

  bool acquire(String scope, String op) =>
      limiter.tryAcquire(scope: scope, operation: op);

  group('allowance', () {
    test('operation allowed under limit', () {
      expect(acquire('u1', FirestoreRateOps.reconcile), isTrue);
      expect(acquire('u1', FirestoreRateOps.pull), isTrue);
    });

    test('repeated identical operation blocked by cooldown', () {
      expect(acquire('u1', FirestoreRateOps.reconcile), isTrue);
      // Same fake instant: cooldown denies the immediate repeat.
      expect(acquire('u1', FirestoreRateOps.reconcile), isFalse);
      // Past the 10s reconcile cooldown: allowed again.
      now = now.add(const Duration(seconds: 11));
      expect(acquire('u1', FirestoreRateOps.reconcile), isTrue);
    });

    test('rolling-window limit engages after many acquisitions', () {
      // Tight profile proves window mechanics deterministically; the
      // production 120-op windows are unreachable in normal operation.
      const tight = FirestoreRateLimit(
        maxOperations: 3,
        window: Duration(seconds: 60),
        cooldown: Duration(seconds: 5),
      );
      final limited = FirestoreRateLimiter(
        now: () => now,
        limits: const {'reconcile': tight},
      );
      bool acquire() =>
          limited.tryAcquire(scope: 'u1', operation: 'reconcile');
      for (var i = 0; i < 3; i++) {
        expect(acquire(), isTrue);
        now = now.add(const Duration(seconds: 6));
      }
      // 4th inside the 60s window: denied even past cooldown.
      now = now.add(const Duration(seconds: 6));
      expect(acquire(), isFalse);
      // Window slides past the oldest hits: allowed again.
      now = now.add(const Duration(seconds: 60));
      expect(acquire(), isTrue);
    });
  });

  group('independence', () {
    test('read/write limits are independent', () {
      expect(acquire('u1', FirestoreRateOps.reconcile), isTrue);
      // Reconcile cooling down does not affect pulls.
      expect(acquire('u1', FirestoreRateOps.reconcile), isFalse);
      expect(acquire('u1', FirestoreRateOps.pull), isTrue);
    });

    test('different operation keys are independent', () {
      expect(acquire('u1', FirestoreRateOps.pull), isTrue);
      expect(acquire('u1', FirestoreRateOps.pull), isFalse);
      expect(acquire('u1', 'some-future-op'), isTrue);
    });

    test('different scopes are independent', () {
      expect(acquire('u1', FirestoreRateOps.pull), isTrue);
      expect(acquire('u1', FirestoreRateOps.pull), isFalse);
      expect(acquire('u2', FirestoreRateOps.pull), isTrue);
    });

    test('unknown operations fail closed, not open', () {
      expect(acquire('u1', 'typo-op'), isTrue);
      // Same strict profile as reconcile: immediate repeat denied.
      expect(acquire('u1', 'typo-op'), isFalse);
    });
  });

  group('reset', () {
    test('resetScope clears one session, keeps others', () {
      expect(acquire('u1', FirestoreRateOps.pull), isTrue);
      expect(acquire('u2', FirestoreRateOps.pull), isTrue);
      limiter.resetScope('u1');
      expect(acquire('u1', FirestoreRateOps.pull), isTrue);
      expect(acquire('u2', FirestoreRateOps.pull), isFalse);
    });

    test('resetAll clears everything', () {
      expect(acquire('u1', FirestoreRateOps.pull), isTrue);
      limiter.resetAll();
      expect(acquire('u1', FirestoreRateOps.pull), isTrue);
    });
  });

  group('no side effects', () {
    test('denial mutates nothing observable', () {
      expect(acquire('u1', FirestoreRateOps.pull), isTrue);
      expect(acquire('u1', FirestoreRateOps.pull), isFalse);
      expect(acquire('u1', FirestoreRateOps.pull), isFalse);
      // Still denied (cooldown), and no exception or state corruption:
      // advancing past cooldown restores allowance exactly.
      now = now.add(const Duration(seconds: 21));
      expect(acquire('u1', FirestoreRateOps.pull), isTrue);
    });

    test('throttled pull retains queued writes; drain unaffected', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final writes = <String>[];
      final processor = SyncQueueProcessor(
        db,
        (path, _) async => writes.add(path),
      );
      await FillUpRepository(db).create(
        fillUp: FillUp(
          id: const Uuid().v4(),
          timestamp: DateTime(2026, 9, 9, 10),
          litres: 12.0,
          odometerKm: 6000,
          isFullTank: true,
        ),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
      var pulls = 0;
      // Mirrors the composition-root onPull gate: deny skips the pull only.
      Future<void> gatedPull() {
        if (!limiter.tryAcquire(
          scope: 'uid-1',
          operation: FirestoreRateOps.pull,
        )) {
          return Future.value();
        }
        pulls++;
        return Future.value();
      }

      // Exhaust the pull allowance, then attempt a throttled pull.
      expect(gatedPull(), completes);
      await gatedPull();
      expect(pulls, 1);
      await gatedPull();
      expect(pulls, 1); // denied: no pull ran
      // Queue entries are retained, never deleted by throttling...
      expect(await db.select(db.syncQueueEntries).get(), hasLength(2));
      // ...and the outbound drain still processes them independently.
      await processor.processPending('uid-1');
      expect(writes, isNotEmpty);
    });
  });
}
