// T-401 — shared recording fakes for ride tests.
//
// Fake LocationProbe and RecordingTaskControl behind the production
// seams. No plugin channels, no GPS, no service.

import 'package:geolocator/geolocator.dart';
import 'package:mainstnd/features/rides/data/ride_recorder.dart';

class FakeProbe implements LocationProbe {
  var notifications = true;
  var services = true;
  var permissionValue = LocationPermission.whileInUse;
  var requestCalled = false;
  var requestResult = LocationPermission.whileInUse;
  var accuracyValue = LocationAccuracyStatus.precise;

  @override
  Future<bool> notificationsAllowed() async => notifications;

  @override
  Future<bool> servicesEnabled() async => services;

  @override
  Future<LocationPermission> permission() async => permissionValue;

  @override
  Future<LocationPermission> requestPermission() async {
    requestCalled = true;
    return requestResult;
  }

  @override
  Future<LocationAccuracyStatus> accuracy() async => accuracyValue;

  @override
  Future<Position> currentPosition() => throw UnimplementedError();
}

class FakeTasks implements RecordingTaskControl {
  final calls = <String>[];
  var failStart = false;
  var running = false;

  @override
  Future<void> ensureInitialized() async {
    calls.add('init');
  }

  @override
  Future<void> start() async {
    calls.add('start');
    if (failStart) throw const RecordingServiceException('denied');
    running = true;
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    running = false;
  }

  @override
  Future<bool> get isRunning async => running;
}
