// T-401 Slice 3 — foreground-service host: plugin init, service
// start/stop, notification, and the background-isolate task handler.
//
// Android-only in practice (the manifest service, the location type,
// and geolocator's AndroidSettings below). No maps, no replay, no
// Firebase, no network, no finalization here: the handler acquires
// fixes and forwards them; the repository owns state. No auto-restart
// on destroy — T-402 owns killed-session recovery, and the database
// already holds every committed point.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';

import 'ride_recorder.dart';

/// Foreground notification channel for ride recording. Separate from
/// the T-315 reminder channel: different lifetime, different purpose.
const String recordingChannelId = 'mainstnd_ride_recording';
const String recordingChannelName = 'Ride recording';
const String recordingChannelDescription =
    'Shows while a ride is being recorded.';

/// Static notification copy: recording is silent by product contract —
/// no live speed, distance, timer, or map, so there is nothing to
/// update the text with.
const String recordingNotificationTitle = 'Recording your ride';
const String recordingNotificationText =
    'MainStnd is recording your ride in the background.';

/// One-time plugin init. Idempotent; safe to call on every startup
/// before any recording. autoRunOnBoot stays false: nothing here
/// restarts recording after reboot or death (T-402 owns recovery, and
/// recovery is an explicit rider choice, never automatic).
void initRecordingService() {
  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: recordingChannelId,
      channelName: recordingChannelName,
      channelDescription: recordingChannelDescription,
      channelImportance: NotificationChannelImportance.LOW,
      priority: NotificationPriority.LOW,
    ),
    iosNotificationOptions: const IOSNotificationOptions(),
    foregroundTaskOptions: ForegroundTaskOptions(
      eventAction: ForegroundTaskEventAction.repeat(
        SAMPLING_INTERVAL.inMilliseconds,
      ),
      autoRunOnBoot: false,
      autoRunOnMyPackageReplaced: false,
      allowWakeLock: true,
      allowWifiLock: false,
    ),
  );
}

/// Production [RecordingTaskControl]: thin throw-mapping over the
/// plugin statics. Trivial by design so tests can fake the seam.
class ForegroundTaskControl implements RecordingTaskControl {
  var _initialized = false;

  @override
  Future<void> ensureInitialized() async {
    if (_initialized) return;
    initRecordingService();
    _initialized = true;
  }

  @override
  Future<void> start() async {
    final result = await FlutterForegroundTask.startService(
      notificationTitle: recordingNotificationTitle,
      notificationText: recordingNotificationText,
      callback: rideTaskEntryPoint,
    );
    if (result is ServiceRequestFailure) {
      throw RecordingServiceException('startService refused: $result');
    }
  }

  @override
  Future<void> stop() async {
    final result = await FlutterForegroundTask.stopService();
    if (result is ServiceRequestFailure) {
      throw RecordingServiceException('stopService refused: $result');
    }
  }

  @override
  Future<bool> get isRunning => FlutterForegroundTask.isRunningService;
}

/// Background-isolate entry point. Registered with the OS by
/// [ForegroundTaskControl.start]; never called directly.
@pragma('vm:entry-point')
void rideTaskEntryPoint() {
  FlutterForegroundTask.setTaskHandler(RideTaskHandler());
}

/// One high-accuracy fix per call. Throws on failure (timeout,
/// unavailable provider) — the pump turns that into a skipped tick.
Future<RecordedFix> acquireRecordingFix() async {
  final position = await Geolocator.getCurrentPosition(
    locationSettings: AndroidSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: GeolocatorProbe.acquireTimeout,
    ),
  );
  return RecordedFix(
    latitude: position.latitude,
    longitude: position.longitude,
    accuracyMeters: position.accuracy,
    altitudeMeters: position.altitude,
    providerTimestamp: position.timestamp,
  );
}

/// The background-isolate sampler. Owns no ride state and touches no
/// database: each tick acquires one fix and forwards its map to the
/// main isolate, which resolves the active ride and appends. Gaps in
/// delivery are gaps in the track, never ride completions.
class RideTaskHandler extends TaskHandler {
  SamplePump? _pump;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    _pump = SamplePump(
      acquire: acquireRecordingFix,
      deliver: (fix) => FlutterForegroundTask.sendDataToMain(fix.toMap()),
      onError: (error) => debugPrint('T-401 sample skipped: $error'),
    );
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    // Void by plugin contract. The pump serializes internally: a tick
    // arriving mid-acquisition is skipped, so slow fixes can never
    // stack concurrent appends.
    unawaited(_pump?.tick());
  }

  @override
  Future<void> onDestroy(DateTime timestamp) async {
    // Intentionally empty: no flush, no restart, no finalization.
    // Committed points are already durable; T-402 detects the orphan.
  }
}
