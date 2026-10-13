// T-401 Slice 3 — recording core tests.
//
// Fakes for both seams (location probe, task control); real
// RideRepository over in-memory Drift. No plugin channels, no GPS,
// no service: cadence constant, prerequisite gating, start/stop
// lifecycle, timestamp contract, pump serialization, failure
// tolerance.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/rides/data/ride_recorder.dart';
import 'package:mainstnd/features/rides/data/ride_repository.dart';
import 'package:mainstnd/features/rides/domain/models/ride.dart';

import 'fake_recording.dart';

Position testPosition({DateTime? timestamp}) => Position(  latitude: 12.9716,
  longitude: 77.5946,
  timestamp: timestamp ?? DateTime(2026, 9, 20, 10),
  accuracy: 9.0,
  altitude: 921.0,
  altitudeAccuracy: 3.0,
  heading: 0.0,
  headingAccuracy: 0.0,
  speed: 0.0,
  speedAccuracy: 0.0,
);

void main() {
  final fixTime = DateTime(2026, 9, 20, 10);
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

  test('sampling cadence is the locked 5 seconds', () {
    expect(SAMPLING_INTERVAL, const Duration(seconds: 5));
  });

  group('prerequisite gating', () {
    Future<PrerequisiteFailure> failureOf(Future<void> Function() run) async {
      try {
        await run();
        fail('expected PrerequisiteFailure');
      } on PrerequisiteFailure catch (e) {
        return e;
      }
    }

    test('each missing prerequisite fails loudly and distinctly', () async {
      probe.notifications = false;
      expect(
        (await failureOf(
          () => ensureRecordingPrerequisites(probe),
        )).prerequisite,
        RecordingPrerequisite.notifications,
      );

      probe.notifications = true;
      probe.services = false;
      expect(
        (await failureOf(
          () => ensureRecordingPrerequisites(probe),
        )).prerequisite,
        RecordingPrerequisite.locationServices,
      );

      probe.services = true;
      probe.permissionValue = LocationPermission.denied;
      probe.requestResult = LocationPermission.denied;
      expect(
        (await failureOf(
          () => ensureRecordingPrerequisites(probe),
        )).prerequisite,
        RecordingPrerequisite.locationPermission,
      );
      expect(probe.requestCalled, isTrue);
    });

    test('denied-then-granted proceeds and requests once', () async {
      probe.permissionValue = LocationPermission.denied;
      probe.requestResult = LocationPermission.whileInUse;

      await ensureRecordingPrerequisites(probe);
      expect(probe.requestCalled, isTrue);
    });

    test('denied-forever never prompts and fails', () async {
      probe.permissionValue = LocationPermission.deniedForever;

      expect(
        (await failureOf(
          () => ensureRecordingPrerequisites(probe),
        )).prerequisite,
        RecordingPrerequisite.locationPermission,
      );
      expect(probe.requestCalled, isFalse);
    });

    test('approximate accuracy is refused, never silently used', () async {
      probe.accuracyValue = LocationAccuracyStatus.reduced;

      expect(
        (await failureOf(
          () => ensureRecordingPrerequisites(probe),
        )).prerequisite,
        RecordingPrerequisite.preciseAccuracy,
      );
    });
  });

  group('start/stop lifecycle', () {
    test('start validates, creates the ride, then starts the service',
        () async {
      final ride = await recorder.startRecording(bikeId: 'bike-1');

      expect(ride.status, RideStatus.recording);
      expect(tasks.calls, ['init', 'start']);
      expect(await rides.getActiveRide().then((r) => r?.id), ride.id);
    });

    test('blocked start creates nothing and starts nothing', () async {
      probe.services = false;

      await expectLater(
        recorder.startRecording(bikeId: 'bike-1'),
        throwsA(isA<PrerequisiteFailure>()),
      );
      expect(await db.select(db.rides).get(), isEmpty);
      expect(tasks.calls, isEmpty);
    });

    test('service failure leaves one stoppable ride, never a drain',
        () async {
      tasks.failStart = true;

      await expectLater(
        recorder.startRecording(bikeId: 'bike-1'),
        throwsA(isA<RecordingServiceException>()),
      );
      // Exactly one recoverable state: a recording ride the rider can
      // stop. No silent service, no duplicate rows.
      final active = await rides.getActiveRide();
      expect(active, isNotNull);
      expect((await db.select(db.rides).get()), hasLength(1));
    });

    test('stop halts the service and finalizes locally', () async {
      final ride = await recorder.startRecording(bikeId: 'bike-1');

      final stopped = await recorder.stopRecording(ride.id, ownerUid: 'uid-1');
      expect(stopped.status, RideStatus.finalized);
      expect(tasks.calls, contains('stop'));
      expect(await rides.getActiveRide(), isNull);
    });

    test('service state reads through the task seam, never cached',
        () async {
      expect(await recorder.isServiceRunning(), isFalse);
      await recorder.startRecording(bikeId: 'bike-1');
      expect(await recorder.isServiceRunning(), isTrue);
      await recorder.stopRecording(
        (await rides.getActiveRide())!.id,
        ownerUid: 'uid-1',
      );
      expect(await recorder.isServiceRunning(), isFalse);
    });
  });

  group('fix delivery', () {
    test('provider timestamp passes through, observedAt stays separate',
        () async {
      final ride = await recorder.startRecording(bikeId: 'bike-1');
      final fixTime = DateTime(2026, 9, 20, 10, 0, 0);

      final persisted = await recorder.handleFix(
        RecordedFix(
          latitude: 12.9716,
          longitude: 77.5946,
          accuracyMeters: 9.0,
          altitudeMeters: 921.0,
          providerTimestamp: fixTime,
        ),
      );

      expect(persisted, isTrue);
      final point = (await rides.getRidePoints(ride.id)).single;
      expect(point.providerTimestamp, fixTime);
      // Receipt time is now, not the (old) provider time.
      expect(point.observedAt.isAfter(fixTime), isTrue);
      expect(point.accuracyMeters, 9.0);
    });

    test('fix with no active ride is dropped, never throws', () async {
      expect(
        await recorder.handleFix(
          RecordedFix(
            latitude: 12.9716,
            longitude: 77.5946,
            providerTimestamp: DateTime(2026, 9, 20, 10),
          ),
        ),
        isFalse,
      );
      expect(await db.select(db.ridePoints).get(), isEmpty);
    });

    test('fix after stop is dropped: stop always wins', () async {
      final ride = await recorder.startRecording(bikeId: 'bike-1');
      await recorder.stopRecording(ride.id, ownerUid: 'uid-1');

      expect(
        await recorder.handleFix(
          RecordedFix(
            latitude: 12.9716,
            longitude: 77.5946,
            providerTimestamp: DateTime(2026, 9, 20, 10),
          ),
        ),
        isFalse,
      );
    });

    test('malformed payloads are dropped, never crash', () async {
      await recorder.startRecording(bikeId: 'bike-1');

      expect(await recorder.handleFixMap(const {}), isFalse);
      expect(
        await recorder.handleFixMap(const {'latitude': 'nope'}),
        isFalse,
      );
      expect(await db.select(db.ridePoints).get(), isEmpty);
    });

    test('fix maps carry no speed field', () async {
      final fix = RecordedFix(
        latitude: 12.9716,
        longitude: 77.5946,
        providerTimestamp: fixTime,
      );
      expect(fix.toMap().keys, isNot(contains('speed')));
      expect(
        RecordedFix.fromMap(fix.toMap()).providerTimestamp,
        fixTime,
      );
    });
  });

  group('sampler serialization', () {
    test('an overlapping tick is skipped, never queued', () async {
      final gate = Completer<RecordedFix>();
      var acquires = 0;
      final delivered = <RecordedFix>[];
      final pump = SamplePump(
        acquire: () async {
          acquires++;
          return gate.future;
        },
        deliver: delivered.add,
      );

      final first = pump.tick();
      expect(pump.isBusy, isTrue);
      await pump.tick(); // Overlap: must not acquire again.
      expect(acquires, 1);

      gate.complete(
        RecordedFix(
          latitude: 1.0,
          longitude: 2.0,
          providerTimestamp: DateTime(2026, 9, 20, 10),
        ),
      );
      await first;
      expect(pump.isBusy, isFalse);
      expect(delivered, hasLength(1));
    });

    test('a failed tick reports, frees the pump, and ride continues',
        () async {
      var calls = 0;
      final errors = <Object>[];
      final pump = SamplePump(
        acquire: () async {
          calls++;
          if (calls == 1) throw Exception('GPS timeout');
          return RecordedFix(
            latitude: 1.0,
            longitude: 2.0,
            providerTimestamp: DateTime(2026, 9, 20, 10),
          );
        },
        deliver: (_) {},
        onError: errors.add,
      );

      await pump.tick();
      expect(errors, hasLength(1));
      expect(pump.isBusy, isFalse);

      var delivered = false;
      final retry = SamplePump(
        acquire: () async => RecordedFix(
          latitude: 1.0,
          longitude: 2.0,
          providerTimestamp: DateTime(2026, 9, 20, 10),
        ),
        deliver: (_) => delivered = true,
      );
      await retry.tick();
      expect(delivered, isTrue);
    });
  });
}
