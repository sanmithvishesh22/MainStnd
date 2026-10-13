// T-401 Slice 3 — ride recording core: prerequisites, sampler pump,
// and the start/stop/deliver boundary the foreground service calls.
//
// Pure Dart apart from the two plugin imports below (geolocator for
// the probe, nothing else): the Android service, task handler, and
// notification wiring live in `ride_task_handler.dart`, and this file
// never imports flutter_foreground_task, Firebase, maps, or another
// feature. Tests inject fakes for both seams.

// ignore_for_file: constant_identifier_names
// (SAMPLING_INTERVAL is the locked T-401 D1 name, uppercase by decision.)
// ignore_for_file: prefer_initializing_formals
// (Named public params onto private fields; same reason as
// vehicle_resolution_service.dart.)

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/models/ride.dart';
import 'ride_repository.dart';

/// Locked T-401 D1: position sampling runs at a fixed 5-second cadence.
/// Named constant, never a literal; the task handler and the tests both
/// read this symbol.
const SAMPLING_INTERVAL = Duration(seconds: 5);

/// One recording prerequisite. Order matches the check order below:
/// cheapest, least surprising denial first.
enum RecordingPrerequisite {
  notifications,
  locationServices,
  locationPermission,
  preciseAccuracy,
}

/// Thrown when a recording prerequisite is unavailable. Carries which
/// one and why, so the caller (later: UI) can explain rather than spin.
/// Never thrown for OEM battery exemptions — those are T-407.
class PrerequisiteFailure implements Exception {
  const PrerequisiteFailure({
    required this.prerequisite,
    required this.detail,
  });

  final RecordingPrerequisite prerequisite;
  final String detail;

  @override
  String toString() =>
      'PrerequisiteFailure: $prerequisite unavailable ($detail).';
}

/// Thrown when the foreground service itself cannot start. The just
/// created recording ride is left standing on purpose (see
/// [RideRecorder.startRecording]): exactly one recoverable state
/// instead of a drained battery with no trace.
class RecordingServiceException implements Exception {
  const RecordingServiceException(this.detail);

  final String detail;

  @override
  String toString() => 'RecordingServiceException: $detail.';
}

/// Test seam over platform location reads. Production is
/// [GeolocatorProbe]; tests inject scripted fakes.
abstract class LocationProbe {
  /// POST_NOTIFICATIONS state (granted below API 33).
  Future<bool> notificationsAllowed();

  /// Device location services (GPS) master switch.
  Future<bool> servicesEnabled();

  Future<LocationPermission> permission();
  Future<LocationPermission> requestPermission();

  /// Approximate-vs-precise grant (Android 12+). Anything but precise
  /// refuses recording — never a silent downgrade.
  Future<LocationAccuracyStatus> accuracy();

  /// One high-accuracy fix. Throws on failure (timeout, unavailable);
  /// the pump treats that as a skipped tick, never a dead ride.
  Future<Position> currentPosition();
}

/// Production probe over geolocator (+ the foreground-task plugin for
/// the notification read only — no recording logic here).
class GeolocatorProbe implements LocationProbe {
  /// Budget for one acquisition: under SAMPLING_INTERVAL so a slow fix
  /// cannot systematically overlap the next tick (the pump skips
  /// overlaps regardless — this just keeps cadence honest).
  static const acquireTimeout = Duration(seconds: 4);

  @override
  Future<bool> notificationsAllowed() async =>
      await FlutterForegroundTask.checkNotificationPermission() ==
      NotificationPermission.granted;

  @override
  Future<bool> servicesEnabled() =>
      Geolocator.isLocationServiceEnabled();

  @override
  Future<LocationPermission> permission() =>
      Geolocator.checkPermission();

  @override
  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();

  @override
  Future<LocationAccuracyStatus> accuracy() =>
      Geolocator.getLocationAccuracy();

  @override
  Future<Position> currentPosition() => Geolocator.getCurrentPosition(
    locationSettings: AndroidSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: acquireTimeout,
    ),
  );
}

/// Test seam over the foreground-service plugin. Production is
/// [ForegroundTaskControl] in `ride_task_handler.dart`; tests inject a
/// recording fake.
abstract class RecordingTaskControl {
  /// One-time plugin init. Idempotent.
  Future<void> ensureInitialized();

  /// Starts the location-type foreground service. Throws
  /// [RecordingServiceException] when the platform refuses.
  Future<void> start();

  /// Stops the service. Best-effort callers catch everything.
  Future<void> stop();

  Future<bool> get isRunning;
}

/// One acquired fix in transit from the background isolate to the
/// repository. Plain value with a channel-safe map (doubles, strings,
/// millis only). No speed field exists anywhere on this path (T-401).
class RecordedFix {
  const RecordedFix({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.altitudeMeters,
    required this.providerTimestamp,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final double? altitudeMeters;

  /// GPS provider fix time, carried through untouched — never replaced
  /// by callback/receipt time (the Spike defect this contract exists
  /// to prevent).
  final DateTime providerTimestamp;

  Map<String, Object?> toMap() => {
    'latitude': latitude,
    'longitude': longitude,
    'accuracyMeters': accuracyMeters,
    'altitudeMeters': altitudeMeters,
    'providerTimestampMillis': providerTimestamp.millisecondsSinceEpoch,
  };

  factory RecordedFix.fromMap(Map<String, Object?> map) => RecordedFix(
    latitude: (map['latitude'] as num).toDouble(),
    longitude: (map['longitude'] as num).toDouble(),
    accuracyMeters: (map['accuracyMeters'] as num?)?.toDouble(),
    altitudeMeters: (map['altitudeMeters'] as num?)?.toDouble(),
    providerTimestamp: DateTime.fromMillisecondsSinceEpoch(
      (map['providerTimestampMillis'] as num).toInt(),
    ),
  );
}

/// Serial sampler: one acquire→deliver operation at a time, ever.
///
/// The plugin fires ticks on schedule whether or not the previous
/// acquisition finished. A tick arriving while busy is SKIPPED, never
/// queued: points stay strictly serial, the database sequence stays
/// authoritative, and a slow GPS cannot stack concurrent appends. An
/// acquisition failure reports to [onError] and frees the pump — one
/// failed tick is a gap, never a ride completion.
class SamplePump {
  SamplePump({
    required Future<RecordedFix> Function() acquire,
    required void Function(RecordedFix fix) deliver,
    this.onError,
  }) : _acquire = acquire,
       _deliver = deliver;

  final Future<RecordedFix> Function() _acquire;
  final void Function(RecordedFix fix) _deliver;
  final void Function(Object error)? onError;

  bool _busy = false;

  @visibleForTesting
  bool get isBusy => _busy;

  Future<void> tick() async {
    if (_busy) return;
    _busy = true;
    try {
      _deliver(await _acquire());
    } catch (error) {
      onError?.call(error);
    } finally {
      _busy = false;
    }
  }
}

/// Verifies every T-401 prerequisite in order. Throws the first
/// [PrerequisiteFailure]; succeeds silently when all hold.
Future<void> ensureRecordingPrerequisites(LocationProbe probe) async {
  if (!await probe.notificationsAllowed()) {
    throw const PrerequisiteFailure(
      prerequisite: RecordingPrerequisite.notifications,
      detail: 'Enable notifications for MainStnd in Android Settings.',
    );
  }
  if (!await probe.servicesEnabled()) {
    throw const PrerequisiteFailure(
      prerequisite: RecordingPrerequisite.locationServices,
      detail: 'Turn on device location (GPS).',
    );
  }
  var permission = await probe.permission();
  if (permission == LocationPermission.denied) {
    permission = await probe.requestPermission();
  }
  if (permission != LocationPermission.whileInUse &&
      permission != LocationPermission.always) {
    throw PrerequisiteFailure(
      prerequisite: RecordingPrerequisite.locationPermission,
      detail: 'Location permission is $permission.',
    );
  }
  if (await probe.accuracy() != LocationAccuracyStatus.precise) {
    throw const PrerequisiteFailure(
      prerequisite: RecordingPrerequisite.preciseAccuracy,
      detail: 'Approximate location is not sufficient for recording.',
    );
  }
}

/// Manual ride recording: the start/stop/deliver boundary.
///
/// Owns no GPS, no service, no UI — those call in. Owns no ride state
/// either: the database (via [RideRepository]) is authoritative, and
/// the service carries no ride id (fixes resolve the active ride on
/// delivery). No sync, no finalization beyond the repository stop.
class RideRecorder {
  RideRecorder({
    required RideRepository rides,
    required LocationProbe probe,
    required RecordingTaskControl tasks,
  }) : _rides = rides,
       _probe = probe,
       _tasks = tasks;

  final RideRepository _rides;
  final LocationProbe _probe;
  final RecordingTaskControl _tasks;

  /// Whether the foreground recording service reports running.
  ///
  /// Read-only probe for the recording-health UI (R1): the panel reads it
  /// through `recordingServiceRunningProvider`, which refreshes on the
  /// same explicit invalidations as the ride state. Never cached here,
  /// never polled.
  Future<bool> isServiceRunning() => _tasks.isRunning;

  /// Manual start: prerequisites → one recording ride → service.
  /// Throws [PrerequisiteFailure], [RideAlreadyRecordingException], or
  /// [RecordingServiceException] (ride left recording and stoppable).
  Future<Ride> startRecording({required String bikeId}) async {
    await ensureRecordingPrerequisites(_probe);
    final ride = await _rides.startRide(bikeId: bikeId);
    try {
      await _tasks.ensureInitialized();
      await _tasks.start();
    } catch (error) {
      throw RecordingServiceException('service start failed: $error');
    }
    return ride;
  }

  /// Manual stop: service first (best-effort), then the repository
  /// stop which owns the real state change — including the T-403
  /// finalization computation and queueing. [ownerUid] scopes the
  /// queue entries and metrics row. Repository errors
  /// (unknown/finalized ride) propagate — they are the truth.
  Future<Ride> stopRecording(String rideId, {required String ownerUid}) async {
    try {
      await _tasks.stop();
    } catch (error) {
      debugPrint('T-401: service stop failed for $rideId: $error');
    }
    return _rides.stopRide(rideId, ownerUid: ownerUid);
  }

  /// Manual resume (T-402): prerequisites, then the repository resume
  /// which owns the real state change, then the service. Mirrors
  /// [startRecording] deliberately, including its failure shape: when
  /// the service refuses, [RecordingServiceException] is thrown and
  /// the ride stays recording — exactly one recoverable state the
  /// rider can stop, never a silent drain.
  Future<Ride> resumeRecording(String rideId) async {
    await ensureRecordingPrerequisites(_probe);
    final ride = await _rides.resumeRide(rideId);
    try {
      await _tasks.ensureInitialized();
      await _tasks.start();
    } catch (error) {
      throw RecordingServiceException('service start failed: $error');
    }
    return ride;
  }

  /// Manual finalise of an interrupted ride (T-402): service teardown
  /// first (best-effort — the session is already dead), then the
  /// repository finalise which owns the real state change including
  /// the T-403 computation and queueing. [ownerUid] scopes the queue
  /// entries and metrics row.
  Future<Ride> finalizeRecording(
    String rideId, {
    required String ownerUid,
  }) async {
    try {
      await _tasks.stop();
    } catch (error) {
      debugPrint('T-402: service stop failed for $rideId: $error');
    }
    return _rides.finalizeInterruptedRide(rideId, ownerUid: ownerUid);
  }

  /// Manual discard of an interrupted ride (T-402): service teardown
  /// first (best-effort), then the explicit repository deletion.
  Future<void> discardRecording(String rideId) async {
    try {
      await _tasks.stop();
    } catch (error) {
      debugPrint('T-402: service stop failed for $rideId: $error');
    }
    return _rides.discardRide(rideId);
  }

  /// Channel-safe entry point for the foreground-service data
  /// callback: parses one fix map and delivers it. Never throws —
  /// malformed payloads are dropped loudly, never crash the callback.
  Future<bool> handleFixMap(Map<String, Object?> map) async {
    try {
      return await handleFix(RecordedFix.fromMap(map));
    } catch (error) {
      debugPrint('T-401: dropping malformed fix payload: $error');
      return false;
    }
  }

  /// Delivers one background-isolate fix to the active ride. Returns
  /// true when a point persisted. False (never a throw) when there is
  /// no active ride or the ride stopped mid-flight — at most one
  /// interval is lost and stop always wins. observedAt is left to
  /// [RideRepository.appendPoint]'s default: local receipt time.
  Future<bool> handleFix(RecordedFix fix) async {
    final active = await _rides.getActiveRide();
    if (active == null) {
      debugPrint('T-401: fix dropped, no active ride.');
      return false;
    }
    try {
      await _rides.appendPoint(
        rideId: active.id,
        latitude: fix.latitude,
        longitude: fix.longitude,
        accuracyMeters: fix.accuracyMeters,
        altitudeMeters: fix.altitudeMeters,
        providerTimestamp: fix.providerTimestamp,
      );
      return true;
    } on RideNotRecordableException {
      debugPrint('T-401: fix dropped, ride ${active.id} stopped mid-flight.');
      return false;
    }
  }
}
