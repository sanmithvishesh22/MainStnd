// T-401 Slice 3 — ride providers: repository and recorder.
//
// Test seams: override the repository with an in-memory database (see
// ride tests) or the recorder's probe/tasks with fakes. The recording
// panel (Slice 4) reads the active ride below; the composition root
// (main.dart) wires init + fix delivery.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_provider.dart';
import '../../../../core/sync/sync_drain_coordinator.dart';
import '../../data/battery_exemption.dart';
import '../../data/ride_recorder.dart';
import '../../data/ride_repository.dart';
import '../../data/ride_task_handler.dart';
import '../../domain/models/ride.dart';

final rideRepositoryProvider = Provider<RideRepository>((ref) {
  return RideRepository(
    ref.watch(appDatabaseProvider),
    onSyncEnqueued: ref.read(syncTriggerProvider).requestDrain,
  );
});

final rideRecorderProvider = Provider<RideRecorder>((ref) {
  return RideRecorder(
    rides: ref.watch(rideRepositoryProvider),
    probe: GeolocatorProbe(),
    tasks: ForegroundTaskControl(),
  );
});

/// The currently recording ride, or null. autoDispose: re-reads fresh
/// on each listen; start/stop explicitly invalidate after mutating so
/// the UI re-derives from the database — never from a cached boolean.
final activeRideProvider = FutureProvider.autoDispose<Ride?>((ref) {
  return ref.watch(rideRepositoryProvider).getActiveRide();
});

/// Whether the foreground recording service reports running, for the
/// recording-health indicator (R1). autoDispose like [activeRideProvider]:
/// evaluated on listen and refreshed by the same explicit invalidations
/// (panel actions, plus one invalidation per persisted fix from the
/// main-isolate delivery callback). Never polled on a timer: a service
/// death with no database change surfaces on the next rebuild or action,
/// which the panel documents rather than hides.
final recordingServiceRunningProvider = FutureProvider.autoDispose<bool>((
  ref,
) {
  return ref.watch(rideRecorderProvider).isServiceRunning();
});

/// Rides awaiting the explicit T-402 resume/finalise/discard choice,
/// oldest first. autoDispose like [activeRideProvider]: every recovery
/// action invalidates after mutating so the choice UI re-derives from
/// the database.
final interruptedRidesProvider =
    FutureProvider.autoDispose<List<Ride>>((ref) {
      return ref.watch(rideRepositoryProvider).getInterruptedRides();
    });

/// Finalized rides for a bike (history), newest first. autoDispose so
/// the UI re-derives from the database after any finalization.
final finalizedRidesProvider = FutureProvider.autoDispose.family<List<Ride>, String>((
  ref,
  bikeId,
) {
  return ref.watch(rideRepositoryProvider).getFinalizedRides(bikeId);
});

/// Battery-exemption platform probe (T-407). Overridable in tests;
/// production reads the OS state through the vendored plugin.
final batteryExemptionProbeProvider = Provider<BatteryExemptionProbe>((ref) {
  return PluginBatteryExemption();
});

/// Whether the OS currently exempts the app from battery
/// optimizations. autoDispose: re-read fresh on each listen. False on
/// any failure — unreadable reads as unprotected, never as exempt —
/// and the advisory UI (not recording) consumes it.
final batteryExemptionGrantedProvider = FutureProvider.autoDispose<bool>((
  ref,
) {
  return ref.watch(batteryExemptionProbeProvider).isExemptionGranted();
});
