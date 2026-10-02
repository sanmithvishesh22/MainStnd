// T-401 Slice 3 — ride providers: repository and recorder.
//
// Test seams: override the repository with an in-memory database (see
// ride tests) or the recorder's probe/tasks with fakes. The recording
// panel (Slice 4) reads the active ride below; the composition root
// (main.dart) wires init + fix delivery.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_provider.dart';
import '../../data/ride_recorder.dart';
import '../../data/ride_repository.dart';
import '../../data/ride_task_handler.dart';
import '../../domain/models/ride.dart';

final rideRepositoryProvider = Provider<RideRepository>((ref) {
  return RideRepository(ref.watch(appDatabaseProvider));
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
