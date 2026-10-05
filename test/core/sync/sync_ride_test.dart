// T-403 — finalized-ride queue processing tests.
//
// A real SyncQueueProcessor over an in-memory Drift database with a
// scripted direct Firestore writer (rides are NOT backend-routed:
// the worker accepts no 'ride' entityType, and firestore.rules allow
// the owner-gated direct write). Proves the ride entityType rides the
// existing selection/backoff/retry/ack machinery identically to the
// other entities. Seeding goes through the real finalization path.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/sync/sync_failure.dart';
import 'package:mainstnd/core/sync/sync_queue_processor.dart';
import 'package:mainstnd/features/rides/data/ride_repository.dart';

void main() {
  late AppDatabase db;
  late String rideId;
  late List<(String, Map<String, dynamic>)> writes;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    writes = [];
    final rides = RideRepository(db);
    final ride = await rides.startRide(bikeId: 'bike-1');
    rideId = ride.id;
    await rides.appendPoint(
      rideId: ride.id,
      latitude: 12.9716,
      longitude: 77.5946,
      providerTimestamp: DateTime(2026, 10, 2, 12),
    );
    await rides.appendPoint(
      rideId: ride.id,
      latitude: 12.9816,
      longitude: 77.5946,
      providerTimestamp: DateTime(2026, 10, 2, 12, 0, 5),
    );
    await rides.stopRide(ride.id, ownerUid: 'uid-1');
  });

  tearDown(() => db.close());

  SyncQueueProcessor processor() =>
      SyncQueueProcessor(db, (path, data) async => writes.add((path, data)));

  test('ride is not backend-routed (direct owner-gated write)', () {
    expect(SyncQueueProcessor.isBackendRouted('ride'), isFalse);
  });

  test('drain pushes the ride to its bike path and acks', () async {
    await processor().processPending('uid-1');

    // Two direct pushes: the finalized ride and the metrics counter.
    // The ride lands exactly on its bike-scoped document path.
    final rideWrites = writes.where((w) => w.$1.endsWith('/rides/$rideId'));
    expect(rideWrites, hasLength(1));
    expect(
      rideWrites.single.$1,
      'users/uid-1/bikes/bike-1/rides/$rideId',
    );
    final data = rideWrites.single.$2;
    expect(data['status'], rideStatusFinalized);
    expect(data['startTime'], isA<DateTime>());
    expect(data['endTime'], isA<DateTime>());
    // Second precision: a test that starts and stops within one
    // second lands endTime == startTime, which the rules (>=) allow.
    expect(
      (data['endTime'] as DateTime).isBefore(data['startTime'] as DateTime),
      isFalse,
    );
    expect(data['distanceKm'], greaterThan(0));
    expect(data['pointCount'], 2);
    expect(data['trackBlob'], isNotEmpty);

    final row = await (db.select(
      db.rides,
    )..where((t) => t.id.equals(rideId))).getSingle();
    expect(row.pendingSync, isFalse);
    expect(
      await db.select(db.syncQueueEntries).get(),
      isEmpty,
    );
  });

  test('failed push keeps the row and the pending entries', () async {
    final failing = SyncQueueProcessor(db, (path, data) async {
      throw SyncFailure(
        SyncFailureCode.unavailable,
        detail: 'offline',
      );
    });
    await failing.processPending('uid-1');

    expect(writes, isEmpty);
    // Both the ride push and the metrics push stay pending retryable.
    final entries = await db.select(db.syncQueueEntries).get();
    expect(entries.map((e) => e.entityType).toSet(), {
      'ride',
      'rider_metrics',
    });
    expect(entries.every((e) => e.syncStatus == 'pending'), isTrue);
    final row = await (db.select(
      db.rides,
    )..where((t) => t.id.equals(rideId))).getSingle();
    expect(row.pendingSync, isTrue);
  });
}
