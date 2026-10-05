// T-402 — killed-session recovery tests.
//
// Real RideRepository over in-memory Drift, real RideRecorder with
// fakes at the platform boundary only. Covers detection, the
// explicit resume/finalise/discard choice, and every guard: orphans
// become interrupted (never auto-resumed), interrupted rides are
// never active, sequences continue across resume, and start coexists
// with an interrupted ride without resolving it.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/rides/data/ride_recorder.dart';
import 'package:mainstnd/features/rides/data/ride_repository.dart';
import 'package:mainstnd/features/rides/domain/models/ride.dart';

import 'fake_recording.dart';

DateTime ts(int day) => DateTime(2026, 9, day, 10);

Future<void> append(RideRepository rides, String rideId,
    {double lat = 12.9716}) {
  return rides.appendPoint(
    rideId: rideId,
    latitude: lat,
    longitude: 77.5946,
    providerTimestamp: ts(20),
  );
}

void main() {
  late AppDatabase db;
  late RideRepository rides;
  late FakeProbe probe;
  late FakeTasks tasks;
  late RideRecorder recorder;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    rides = RideRepository(db);
    probe = FakeProbe();
    tasks = FakeTasks();
    recorder = RideRecorder(rides: rides, probe: probe, tasks: tasks);
  });

  tearDown(() => db.close());

  group('detection', () {
    test('orphan recording rides are marked interrupted, finalized left alone',
        () async {
      final done = await rides.startRide(bikeId: 'bike-2');
      await rides.stopRide(done.id, ownerUid: 'uid-1');
      final orphan = await rides.startRide(bikeId: 'bike-1');
      await append(rides, orphan.id);

      final marked = await rides.recoverInterruptedRides();
      expect(marked.map((r) => r.id), [orphan.id]);
      expect(marked.single.status, RideStatus.interrupted);
      expect((await rides.getRide(done.id))?.status, RideStatus.finalized);
      expect((await rides.getRidePoints(orphan.id)), hasLength(1));
    });

    test('recovery is idempotent and empty when nothing is orphaned',
        () async {
      expect(await rides.recoverInterruptedRides(), isEmpty);
      final ride = await rides.startRide(bikeId: 'bike-1');
      expect((await rides.recoverInterruptedRides()).single.id, ride.id);
      expect(await rides.recoverInterruptedRides(), isEmpty);
    });

    test('interrupted rides are listed oldest-first', () async {
      // Two orphans at once (pathological kill shape): insert directly
      // with distinct starts, then recover both.
      final now = DateTime(2026, 9, 20, 10);
      for (final id in ['older', 'newer']) {
        await db.into(db.rides).insert(
          RidesCompanion.insert(
            id: id,
            bikeId: 'bike-1',
            status: rideStatusRecording,
            startedAt: id == 'older' ? ts(18) : ts(19),
            updatedAt: now,
          ),
        );
      }
      await rides.recoverInterruptedRides();
      expect(
        (await rides.getInterruptedRides()).map((r) => r.id),
        ['older', 'newer'],
      );
    });

    test('interrupted rides are never active and reject fixes and stop',
        () async {
      final ride = await rides.startRide(bikeId: 'bike-1');
      await rides.recoverInterruptedRides();

      expect(await rides.getActiveRide(), isNull);
      await expectLater(
        rides.appendPoint(
          rideId: ride.id,
          latitude: 12.0,
          longitude: 77.0,
          providerTimestamp: ts(20),
        ),
        throwsA(isA<RideNotRecordableException>()),
      );
      await expectLater(
        rides.stopRide(ride.id, ownerUid: 'uid-1'),
        throwsA(isA<RideNotRecordableException>()),
      );
    });
  });

  group('resume', () {
    test('resume returns to recording and the sequence continues', () async {
      final ride = await rides.startRide(bikeId: 'bike-1');
      await append(rides, ride.id);
      await rides.recoverInterruptedRides();

      final resumed = await recorder.resumeRecording(ride.id);
      expect(resumed.status, RideStatus.recording);
      expect(tasks.calls, ['init', 'start']);
      expect(await rides.getActiveRide().then((r) => r?.id), ride.id);

      await recorder.handleFix(
        RecordedFix(
          latitude: 13.0,
          longitude: 78.0,
          providerTimestamp: ts(21),
        ),
      );
      expect(
        (await rides.getRidePoints(ride.id)).map((p) => p.sequence),
        [1, 2],
      );
      expect((await rides.getRide(ride.id))?.pointCount, 2);
    });

    test('resume is blocked while another ride records', () async {
      final orphan = await rides.startRide(bikeId: 'bike-1');
      await rides.recoverInterruptedRides();
      await rides.startRide(bikeId: 'bike-2');

      await expectLater(
        recorder.resumeRecording(orphan.id),
        throwsA(isA<RideAlreadyRecordingException>()),
      );
      expect(
        (await rides.getRide(orphan.id))?.status,
        RideStatus.interrupted,
      );
    });

    test('resume rejects finalized, unknown, and blank rides', () async {
      final ride = await rides.startRide(bikeId: 'bike-1');
      await expectLater(
        rides.resumeRide(ride.id),
        throwsA(isA<RideNotRecordableException>()),
      );
      await rides.stopRide(ride.id, ownerUid: 'uid-1');
      await expectLater(
        rides.resumeRide(ride.id),
        throwsA(isA<RideNotRecordableException>()),
      );
      await expectLater(
        rides.resumeRide('nope'),
        throwsA(isA<RideNotFoundException>()),
      );
      await expectLater(rides.resumeRide('  '), throwsArgumentError);
    });

    test('resume validates prerequisites before touching the ride',
        () async {
      final ride = await rides.startRide(bikeId: 'bike-1');
      await rides.recoverInterruptedRides();
      probe.services = false;

      await expectLater(
        recorder.resumeRecording(ride.id),
        throwsA(isA<PrerequisiteFailure>()),
      );
      expect(
        (await rides.getRide(ride.id))?.status,
        RideStatus.interrupted,
      );
      expect(tasks.calls, isEmpty);
    });
  });

  group('finalise', () {
    test('finalise sets endedAt, keeps points, clears active', () async {
      final ride = await rides.startRide(bikeId: 'bike-1');
      await append(rides, ride.id);
      await append(rides, ride.id);
      await rides.recoverInterruptedRides();

      final done = await recorder.finalizeRecording(ride.id, ownerUid: 'uid-1');
      expect(done.status, RideStatus.finalized);
      expect(done.endedAt, isNotNull);
      expect((await rides.getRidePoints(ride.id)), hasLength(2));
      expect(await rides.getActiveRide(), isNull);
      expect(tasks.calls, contains('stop'));
    });

    test('finalise rejects recording, finalized, unknown, and blank',
        () async {
      final ride = await rides.startRide(bikeId: 'bike-1');
      await expectLater(
        rides.finalizeInterruptedRide(ride.id, ownerUid: 'uid-1'),
        throwsA(isA<RideNotRecordableException>()),
      );
      await rides.stopRide(ride.id, ownerUid: 'uid-1');
      await expectLater(
        rides.finalizeInterruptedRide(ride.id, ownerUid: 'uid-1'),
        throwsA(isA<RideNotRecordableException>()),
      );
      await expectLater(
        rides.finalizeInterruptedRide('nope', ownerUid: 'uid-1'),
        throwsA(isA<RideNotFoundException>()),
      );
      await expectLater(
        rides.finalizeInterruptedRide('  ', ownerUid: 'uid-1'),
        throwsArgumentError,
      );
    });
  });

  group('discard', () {
    test('discard deletes the ride and its points, nothing else', () async {
      final kept = await rides.startRide(bikeId: 'bike-2');
      await rides.stopRide(kept.id, ownerUid: 'uid-1');
      final doomed = await rides.startRide(bikeId: 'bike-1');
      await append(rides, doomed.id);
      await rides.recoverInterruptedRides();

      await recorder.discardRecording(doomed.id);
      expect(await rides.getRide(doomed.id), isNull);
      expect(
        await (db.select(db.ridePoints)
              ..where((t) => t.rideId.equals(doomed.id)))
            .get(),
        isEmpty,
      );
      expect(await rides.getRide(kept.id), isNotNull);
      expect(tasks.calls, contains('stop'));
    });

    test('discard rejects recording, finalized, unknown, and blank',
        () async {
      final ride = await rides.startRide(bikeId: 'bike-1');
      await expectLater(
        rides.discardRide(ride.id),
        throwsA(isA<RideNotRecordableException>()),
      );
      await rides.stopRide(ride.id, ownerUid: 'uid-1');
      await expectLater(
        rides.discardRide(ride.id),
        throwsA(isA<RideNotRecordableException>()),
      );
      await expectLater(
        rides.discardRide('nope'),
        throwsA(isA<RideNotFoundException>()),
      );
      await expectLater(rides.discardRide('  '), throwsArgumentError);
    });
  });

  group('coexistence', () {
    test('a fresh start never resolves an interrupted ride', () async {
      final orphan = await rides.startRide(bikeId: 'bike-1');
      await rides.recoverInterruptedRides();

      final fresh = await rides.startRide(bikeId: 'bike-1');
      expect(fresh.status, RideStatus.recording);
      expect(
        (await rides.getRide(orphan.id))?.status,
        RideStatus.interrupted,
      );
      expect(
        (await rides.getInterruptedRides()).map((r) => r.id),
        [orphan.id],
      );
    });
  });
}
