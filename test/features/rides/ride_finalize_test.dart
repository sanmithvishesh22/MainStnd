// T-403 — finalization tests: stop and interrupted-finalise share
// one computed, counted, queued write set.
//
// Real RideRepository over in-memory Drift. Proves stop/finalise
// store distanceKm + trackBlob, bump ridesLogged exactly once,
// enqueue exactly one ride push plus the coalesced metrics push, and
// request exactly one drain — while rejections write nothing.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/rides/data/ride_repository.dart';
import 'package:mainstnd/features/rides/domain/models/ride.dart';
import 'package:mainstnd/features/rides/domain/ride_computation.dart';

DateTime ts(int day) => DateTime(2026, 9, day, 10);

Future<void> append(
  RideRepository rides,
  String rideId, {
  double lat = 12.9716,
  double lon = 77.5946,
}) {
  return rides.appendPoint(
    rideId: rideId,
    latitude: lat,
    longitude: lon,
    accuracyMeters: 5.0,
    altitudeMeters: 900.0,
    providerTimestamp: ts(20),
  );
}

Future<List<SyncQueueEntryRow>> queue(AppDatabase db) =>
    db.select(db.syncQueueEntries).get();

void main() {
  late AppDatabase db;
  late RideRepository rides;
  late int drains;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    drains = 0;
    rides = RideRepository(db, onSyncEnqueued: () => drains++);
  });

  tearDown(() => db.close());

  test('stop computes, counts, queues, and drains once', () async {
    final ride = await rides.startRide(bikeId: 'bike-1');
    await append(rides, ride.id);
    await append(rides, ride.id, lat: 12.9816);

    final stopped = await rides.stopRide(ride.id, ownerUid: 'uid-1');

    expect(stopped.status, RideStatus.finalized);
    expect(stopped.endedAt, isNotNull);
    expect(stopped.distanceKm, greaterThan(0));
    final row = (await db.select(db.rides).getSingle());
    expect(row.distanceKm, stopped.distanceKm);
    expect(row.trackBlob, isNotNull);

    // The blob replays the exact committed track.
    final replayed = decodeTrackBlob(ride.id, row.trackBlob!);
    expect(replayed.map((p) => p.sequence), [1, 2]);
    expect(replayed.map((p) => p.latitude), [12.9716, 12.9816]);

    // One counter bump, existing counters preserved.
    final metrics = await (db.select(
      db.riderMetrics,
    )..where((t) => t.ownerUid.equals('uid-1'))).getSingle();
    expect(metrics.ridesLogged, 1);
    expect(metrics.fillUpsLogged, 0);
    expect(metrics.servicesLogged, 0);

    // Exactly one ride push plus the coalesced metrics push.
    final entries = await queue(db);
    expect(entries.map((e) => e.entityType).toList()..sort(), [
      'ride',
      'rider_metrics',
    ]);
    final rideEntry = entries.firstWhere((e) => e.entityType == 'ride');
    expect(rideEntry.entityId, ride.id);
    expect(rideEntry.parentPath, 'users/uid-1/bikes/bike-1');
    expect(rideEntry.operation, 'create');
    expect(rideEntry.syncStatus, 'pending');
    expect(drains, 1);
  });

  test('empty track finalizes with zero distance and an empty blob',
      () async {
    final ride = await rides.startRide(bikeId: 'bike-1');

    final stopped = await rides.stopRide(ride.id, ownerUid: 'uid-1');

    expect(stopped.status, RideStatus.finalized);
    expect(stopped.distanceKm, 0.0);
    final blobRow = await db.select(db.rides).getSingle();
    expect(
      decodeTrackBlob(ride.id, blobRow.trackBlob!),
      isEmpty,
    );
  });

  test('interrupted finalise computes and queues identically', () async {
    final ride = await rides.startRide(bikeId: 'bike-1');
    await append(rides, ride.id);
    await rides.recoverInterruptedRides();

    final done = await rides.finalizeInterruptedRide(
      ride.id,
      ownerUid: 'uid-1',
    );

    expect(done.status, RideStatus.finalized);
    expect(done.distanceKm, 0.0);
    final blobRow = await db.select(db.rides).getSingle();
    expect(blobRow.trackBlob, isNotNull);
    final entries = await queue(db);
    expect(entries.map((e) => e.entityType).toList()..sort(), [
      'ride',
      'rider_metrics',
    ]);
    final metrics = await (db.select(
      db.riderMetrics,
    )..where((t) => t.ownerUid.equals('uid-1'))).getSingle();
    expect(metrics.ridesLogged, 1);
    expect(drains, 1);
  });

  test('failed finalization writes nothing and drains nothing', () async {
    final ride = await rides.startRide(bikeId: 'bike-1');
    await append(rides, ride.id);
    await rides.stopRide(ride.id, ownerUid: 'uid-1');

    // Second stop is rejected: no second count, no second queue pair.
    await expectLater(
      rides.stopRide(ride.id, ownerUid: 'uid-1'),
      throwsA(isA<RideNotRecordableException>()),
    );
    await expectLater(
      rides.stopRide('nope', ownerUid: 'uid-1'),
      throwsA(isA<RideNotFoundException>()),
    );
    expect((await queue(db)), hasLength(2));
    final metrics = await (db.select(
      db.riderMetrics,
    )..where((t) => t.ownerUid.equals('uid-1'))).getSingle();
    expect(metrics.ridesLogged, 1);
    expect(drains, 1);
  });

  test('two finalizations count twice with independent queues', () async {
    final first = await rides.startRide(bikeId: 'bike-1');
    await rides.stopRide(first.id, ownerUid: 'uid-1');
    final second = await rides.startRide(bikeId: 'bike-1');
    await rides.stopRide(second.id, ownerUid: 'uid-1');

    final metrics = await (db.select(
      db.riderMetrics,
    )..where((t) => t.ownerUid.equals('uid-1'))).getSingle();
    expect(metrics.ridesLogged, 2);
    // Two ride pushes; the metrics pushes coalesced to one pending.
    final entries = await queue(db);
    expect(
      entries.where((e) => e.entityType == 'ride'),
      hasLength(2),
    );
    expect(
      entries.where((e) => e.entityType == 'rider_metrics'),
      hasLength(1),
    );
    expect(drains, 2);
  });
}
