// T-404 — track replay tests: the retained raw points are the
// replay/recompute source, never the compressed blob.
//
// Real RideRepository over in-memory Drift. Proves replay returns
// sequence-ordered points in every lifecycle state, rejects unknown
// and blank rides, recomputes the exact finalized figures from the
// replay alone, and keeps working when the blob is gone.

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/rides/data/ride_repository.dart';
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

void main() {
  late AppDatabase db;
  late RideRepository rides;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    rides = RideRepository(db);
  });

  tearDown(() => db.close());

  test('replay returns sequence-ordered points while recording', () async {
    final ride = await rides.startRide(bikeId: 'bike-1');
    await append(rides, ride.id, lat: 12.0);
    await append(rides, ride.id, lat: 12.1);

    final replayed = await rides.replayRide(ride.id);
    expect(replayed.map((p) => p.sequence), [1, 2]);
    expect(replayed.map((p) => p.latitude), [12.0, 12.1]);
    expect(replayed.map((p) => p.rideId), [ride.id, ride.id]);
  });

  test('replay works for interrupted and finalized rides', () async {
    final ride = await rides.startRide(bikeId: 'bike-1');
    await append(rides, ride.id);
    await rides.recoverInterruptedRides();
    expect(
      (await rides.replayRide(ride.id)).map((p) => p.sequence),
      [1],
    );

    await rides.finalizeInterruptedRide(ride.id, ownerUid: 'uid-1');
    expect(
      (await rides.replayRide(ride.id)).map((p) => p.sequence),
      [1],
    );
  });

  test('replay rejects unknown and blank rides', () async {
    await expectLater(
      rides.replayRide('nope'),
      throwsA(isA<RideNotFoundException>()),
    );
    await expectLater(rides.replayRide('  '), throwsArgumentError);
  });

  test('recompute from replay matches the finalized figures', () async {
    final ride = await rides.startRide(bikeId: 'bike-1');
    await append(rides, ride.id, lat: 12.9716);
    await append(rides, ride.id, lat: 12.9816);
    await rides.stopRide(ride.id, ownerUid: 'uid-1');

    final stored = (await db.select(db.rides).getSingle());
    final recomputed = computeRide(await rides.replayRide(ride.id));
    expect(recomputed.distanceKm, stored.distanceKm);
    expect(recomputed.distanceKm, greaterThan(0));
  });

  test('replay and recompute survive a missing blob', () async {
    final ride = await rides.startRide(bikeId: 'bike-1');
    await append(rides, ride.id, lat: 12.9716);
    await append(rides, ride.id, lat: 12.9816);
    await rides.stopRide(ride.id, ownerUid: 'uid-1');

    // Simulate blob loss: replay must not consult it.
    await (db.update(
      db.rides,
    )..where((t) => t.id.equals(ride.id))).write(
      const RidesCompanion(trackBlob: Value(null)),
    );

    final replayed = await rides.replayRide(ride.id);
    expect(replayed.map((p) => p.sequence), [1, 2]);
    expect(computeRide(replayed).distanceKm, greaterThan(0));
  });

  test('empty ride replays to an empty track', () async {
    final ride = await rides.startRide(bikeId: 'bike-1');
    expect(await rides.replayRide(ride.id), isEmpty);
  });
}
