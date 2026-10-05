// T-401 Slice 2 — ride repository tests.
//
// Real repository over an in-memory Drift database. No GPS, no
// service, no sync: start/append/read/stop, the transactional
// sequence contract, lifecycle guards, and ownership isolation.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/rides/data/ride_repository.dart';
import 'package:mainstnd/features/rides/domain/models/ride.dart';

void main() {
  late AppDatabase db;
  late RideRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = RideRepository(db);
  });

  tearDown(() => db.close());

  DateTime ts(int year, int month, int day, [int hour = 10]) =>
      DateTime(year, month, day, hour);

  Future<RidePoint> append(
    String rideId, {
    int latOffset = 0,
    DateTime? providerTimestamp,
  }) => repo.appendPoint(
    rideId: rideId,
    latitude: 12.9716 + latOffset,
    longitude: 77.5946,
    providerTimestamp: providerTimestamp ?? ts(2026, 9, 20),
  );

  test('start creates one recording ride with identity and context',
      () async {
    final ride = await repo.startRide(bikeId: 'bike-1');

    expect(ride.id, isNotEmpty);
    expect(ride.bikeId, 'bike-1');
    expect(ride.status, RideStatus.recording);
    expect(ride.pointCount, 0);
    expect(ride.endedAt, isNull);
    expect((await db.select(db.rides).get()), hasLength(1));
    expect(await repo.getActiveRide().then((r) => r?.id), ride.id);
  });

  test('a second start while recording is rejected', () async {
    final first = await repo.startRide(bikeId: 'bike-1');

    await expectLater(
      repo.startRide(bikeId: 'bike-1'),
      throwsA(
        isA<RideAlreadyRecordingException>().having(
          (e) => e.existingRideId,
          'existingRideId',
          first.id,
        ),
      ),
    );
    expect(await db.select(db.rides).get(), hasLength(1));
  });

  test('starting again works after the first ride stops', () async {
    final first = await repo.startRide(bikeId: 'bike-1');
    await repo.stopRide(first.id, ownerUid: 'uid-1');

    final second = await repo.startRide(bikeId: 'bike-1');
    expect(second.id, isNot(first.id));
    expect(second.status, RideStatus.recording);
  });

  test('first point gets sequence 1, later points 2, 3', () async {
    final ride = await repo.startRide(bikeId: 'bike-1');

    expect((await append(ride.id)).sequence, 1);
    expect((await append(ride.id)).sequence, 2);
    expect((await append(ride.id)).sequence, 3);
    expect((await repo.getRide(ride.id))?.pointCount, 3);
  });

  test('sequence continues from the database after recreation', () async {
    final ride = await repo.startRide(bikeId: 'bike-1');
    await append(ride.id);
    await append(ride.id);

    // Fresh repository over the same database = recorder restart.
    final fresh = RideRepository(db);
    final third = await fresh.appendPoint(
      rideId: ride.id,
      latitude: 12.9716,
      longitude: 77.5946,
      providerTimestamp: ts(2026, 9, 20),
    );
    expect(third.sequence, 3);
  });

  test('out-of-order fix timestamps still read in sequence order',
      () async {
    final ride = await repo.startRide(bikeId: 'bike-1');
    await append(ride.id,
        latOffset: 2, providerTimestamp: ts(2026, 9, 20, 12));
    await append(ride.id,
        latOffset: 0, providerTimestamp: ts(2026, 9, 20, 10));
    await append(ride.id,
        latOffset: 1, providerTimestamp: ts(2026, 9, 20, 11));

    final points = await repo.getRidePoints(ride.id);
    expect(points.map((p) => p.sequence), [1, 2, 3]);
    expect(points.map((p) => p.latitude),
        [12.9716 + 2, 12.9716, 12.9716 + 1]);
  });

  test('failed append leaves no point and pointCount unchanged', () async {
    final ride = await repo.startRide(bikeId: 'bike-1');
    await append(ride.id);

    await expectLater(
      repo.appendPoint(
        rideId: ride.id,
        latitude: 999.0,
        longitude: 77.5946,
        providerTimestamp: ts(2026, 9, 20),
      ),
      throwsArgumentError,
    );
    expect((await repo.getRidePoints(ride.id)).map((p) => p.sequence), [1]);
    expect((await repo.getRide(ride.id))?.pointCount, 1);
  });

  test('append to a finalized ride is rejected', () async {
    final ride = await repo.startRide(bikeId: 'bike-1');
    await repo.stopRide(ride.id, ownerUid: 'uid-1');

    await expectLater(
      append(ride.id),
      throwsA(isA<RideNotRecordableException>()),
    );
    expect(await repo.getRidePoints(ride.id), isEmpty);
  });

  test('append to an unknown ride is rejected', () async {
    await expectLater(
      append('no-such-ride'),
      throwsA(isA<RideNotFoundException>()),
    );
  });

  test('stop sets endedAt and finalized, points remain', () async {
    final ride = await repo.startRide(bikeId: 'bike-1');
    await append(ride.id);
    await append(ride.id);

    final stopped = await repo.stopRide(
      ride.id,
      ownerUid: 'uid-1',
      endedAt: ts(2026, 9, 20, 11),
    );
    expect(stopped.status, RideStatus.finalized);
    expect(stopped.endedAt, ts(2026, 9, 20, 11));
    expect(await repo.getActiveRide(), isNull);
    // Raw points remain; T-403 finalization additionally computed
    // figures, bumped the counter, and queued the pushes (covered in
    // the finalization tests — this test pins the stop lifecycle).
    expect((await repo.getRidePoints(ride.id)).map((p) => p.sequence),
        [1, 2]);
  });

  test('stopping twice or stopping unknown is rejected', () async {
    final ride = await repo.startRide(bikeId: 'bike-1');
    await repo.stopRide(ride.id, ownerUid: 'uid-1');

    await expectLater(
      repo.stopRide(ride.id, ownerUid: 'uid-1'),
      throwsA(isA<RideNotRecordableException>()),
    );
    await expectLater(
      repo.stopRide('no-such-ride', ownerUid: 'uid-1'),
      throwsA(isA<RideNotFoundException>()),
    );
  });

  test('blank bike or ride ids are rejected on writes', () async {
    await expectLater(
      repo.startRide(bikeId: '   '),
      throwsArgumentError,
    );
    await expectLater(
      repo.appendPoint(
        rideId: '   ',
        latitude: 12.9716,
        longitude: 77.5946,
        providerTimestamp: ts(2026, 9, 20),
      ),
      throwsArgumentError,
    );
    await expectLater(
      repo.stopRide('   ', ownerUid: 'uid-1'),
      throwsArgumentError,
    );
    // Reads stay total: unknown ids yield null/empty, never throw.
    expect(await repo.getRide('no-such-ride'), isNull);
    expect(await repo.getRidePoints('no-such-ride'), isEmpty);
  });

  test('points never leak across rides', () async {
    final first = await repo.startRide(bikeId: 'bike-1');
    await append(first.id);
    await repo.stopRide(first.id, ownerUid: 'uid-1');
    final second = await repo.startRide(bikeId: 'bike-2');
    await append(second.id);
    await append(second.id);

    expect((await repo.getRidePoints(first.id)).map((p) => p.sequence),
        [1]);
    expect((await repo.getRidePoints(second.id)).map((p) => p.sequence),
        [1, 2]);
    expect((await repo.getRide(first.id))?.bikeId, 'bike-1');
    expect((await repo.getRide(second.id))?.bikeId, 'bike-2');
  });

  test('duplicate sequence identity is enforced by the schema', () async {
    final ride = await repo.startRide(bikeId: 'bike-1');
    await append(ride.id);

    // The repository never produces these (it assigns MAX + 1), so the
    // raw constraint is the backstop under test here.
    await expectLater(
      db.into(db.ridePoints).insert(
        RidePointsCompanion.insert(
          rideId: ride.id,
          sequence: 1,
          latitude: 12.0,
          longitude: 77.0,
          providerTimestamp: ts(2026, 9, 20),
          observedAt: ts(2026, 9, 20),
        ),
      ),
      throwsA(isA<Exception>()),
    );
    expect((await repo.getRide(ride.id))?.pointCount, 1);
  });
}
