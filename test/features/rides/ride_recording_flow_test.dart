// T-401 Slice 3 — recorder-to-repository wiring tests.
//
// End-to-end through the production seam graph with fakes only at the
// platform boundary (probe, task control): real RideRecorder over a
// real RideRepository on in-memory Drift. Proves the Slice 3 promise:
// fixes become ordered points, sequences and pointCount stay
// consistent, stop/restart never duplicates or corrupts.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/rides/data/ride_recorder.dart';
import 'package:mainstnd/features/rides/data/ride_repository.dart';
import 'package:mainstnd/features/rides/domain/models/ride.dart';

import 'fake_recording.dart';

/// FakeTasks whose stop throws: service teardown is best-effort and
/// must never block finalization.
class _FailingStopTasks extends FakeTasks {
  @override
  Future<void> stop() async {
    calls.add('stop');
    running = false;
    throw const RecordingServiceException('teardown refused');
  }
}

RecordedFix fixAt(double lat, double lon, DateTime at) => RecordedFix(
  latitude: lat,
  longitude: lon,
  accuracyMeters: 5.0,
  altitudeMeters: 900.0,
  providerTimestamp: at,
);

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

  test('full flow: start, ordered fixes, stop keeps every point', () async {
    final ride = await recorder.startRecording(bikeId: 'bike-1');

    expect(await recorder.handleFix(fixAt(12.0, 77.0, DateTime(2026, 10, 2, 12))), isTrue);
    expect(await recorder.handleFix(fixAt(12.1, 77.1, DateTime(2026, 10, 2, 12, 0, 5))), isTrue);
    expect(await recorder.handleFix(fixAt(12.2, 77.2, DateTime(2026, 10, 2, 12, 0, 10))), isTrue);

    final points = await rides.getRidePoints(ride.id);
    expect(points.map((p) => p.sequence), [1, 2, 3]);
    expect(points.map((p) => p.latitude), [12.0, 12.1, 12.2]);
    expect(points.map((p) => p.accuracyMeters), [5.0, 5.0, 5.0]);
    expect((await rides.getRide(ride.id))?.pointCount, 3);

    final stopped = await recorder.stopRecording(ride.id, ownerUid: 'uid-1');
    expect(stopped.status, RideStatus.finalized);
    expect((await rides.getRidePoints(ride.id)), hasLength(3));
    expect(await rides.getActiveRide(), isNull);
  });

  test('duplicate delivery of one fix appends ordered points, never corrupts',
      () async {
    final ride = await recorder.startRecording(bikeId: 'bike-1');
    final map = fixAt(12.0, 77.0, DateTime(2026, 10, 2, 12)).toMap();

    expect(await recorder.handleFixMap(map), isTrue);
    expect(await recorder.handleFixMap(Map<String, Object?>.from(map)), isTrue);

    final points = await rides.getRidePoints(ride.id);
    expect(points.map((p) => p.sequence), [1, 2]);
    expect((await rides.getRide(ride.id))?.pointCount, 2);
  });

  test('restart after stop starts a fresh sequence on a new ride', () async {
    final first = await recorder.startRecording(bikeId: 'bike-1');
    await recorder.handleFix(fixAt(12.0, 77.0, DateTime(2026, 10, 2, 12)));
    await recorder.stopRecording(first.id, ownerUid: 'uid-1');

    final second = await recorder.startRecording(bikeId: 'bike-1');
    expect(second.id, isNot(first.id));
    await recorder.handleFix(fixAt(13.0, 78.0, DateTime(2026, 10, 2, 13)));

    expect(
      (await rides.getRidePoints(second.id)).map((p) => p.sequence),
      [1],
    );
    expect((await rides.getRidePoints(first.id)).map((p) => p.sequence), [1]);
    expect((await rides.getRide(first.id))?.pointCount, 1);
    expect((await rides.getRide(second.id))?.pointCount, 1);
  });

  test('service teardown failure still finalizes the ride', () async {
    final throwing = RideRecorder(
      rides: rides,
      probe: probe,
      tasks: _FailingStopTasks(),
    );
    final ride = await throwing.startRecording(bikeId: 'bike-1');

    final stopped = await throwing.stopRecording(ride.id, ownerUid: 'uid-1');
    expect(stopped.status, RideStatus.finalized);
    expect(await rides.getActiveRide(), isNull);
  });

  test('always permission is accepted like while-in-use', () async {
    probe.permissionValue = LocationPermission.always;
    await ensureRecordingPrerequisites(probe);
  });

  test('with everything denied, notifications fail first', () async {
    probe
      ..notifications = false
      ..services = false
      ..permissionValue = LocationPermission.deniedForever
      ..accuracyValue = LocationAccuracyStatus.reduced;
    try {
      await ensureRecordingPrerequisites(probe);
      fail('expected PrerequisiteFailure');
    } on PrerequisiteFailure catch (e) {
      expect(e.prerequisite, RecordingPrerequisite.notifications);
    }
  });
}
