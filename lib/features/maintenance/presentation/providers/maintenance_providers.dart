import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_provider.dart';
import '../../../../core/bikes/bike_repository.dart';
import '../../data/service_interval_rules_repository.dart';
import '../../data/service_records_repository.dart';
import '../../data/unresolved_capture_repository.dart';
import '../../data/vehicle_resolution_service.dart';
import '../../data/vehicles_repository.dart';
import '../../domain/models/service_interval_rule.dart';
import '../../domain/models/service_record.dart';
import '../../domain/reminder_calculator.dart';
import '../../domain/vehicle_resolver.dart';

// ---------------------------------------------------------------
// Repositories
// ---------------------------------------------------------------

final serviceIntervalRulesRepositoryProvider =
    Provider<ServiceIntervalRulesRepository>((ref) {
      return ServiceIntervalRulesRepository(ref.watch(appDatabaseProvider));
    });

final serviceRecordsRepositoryProvider = Provider<ServiceRecordsRepository>((
  ref,
) {
  return ServiceRecordsRepository();
});

final bikeRepositoryProvider = Provider<BikeRepository>((ref) {
  return BikeRepository();
});

final reminderCalculatorProvider = Provider<ReminderCalculator>((ref) {
  return const ReminderCalculator();
});

final vehiclesRepositoryProvider = Provider<VehiclesRepository>((ref) {
  return VehiclesRepository(ref.watch(appDatabaseProvider));
});

final unresolvedCaptureRepositoryProvider =
    Provider<UnresolvedCaptureRepository>((ref) {
      return UnresolvedCaptureRepository(ref.watch(appDatabaseProvider));
    });

final vehicleResolverProvider = Provider<VehicleResolver>((ref) {
  return const VehicleResolver();
});

// ---------------------------------------------------------------
// Bike
// ---------------------------------------------------------------

/// Streams all bikes for a user.
///
/// autoDispose: this owns an auth-gated Firestore listener, so its
/// lifetime must end with the signed-in session. Otherwise the
/// subscription survives sign-out, the backend re-evaluates it with
/// null auth (PERMISSION_DENIED), and the latched error poisons the
/// next sign-in with the same uid instead of a fresh listener.
final bikesStreamProvider =
    StreamProvider.autoDispose.family<List<Bike>, String>((ref, uid) {
      final repo = ref.watch(bikeRepositoryProvider);
      return repo.watchAll(uid);
    });

/// Streams `users/{uid}/bikes/{bikeId}`, keyed by both.
///
/// T-111: the uid arrives as part of the family key instead of being read
/// out of the auth feature. A signed-in uid is the caller's fact, and the
/// caller is `main.dart` -- the composition root, and the only file allowed
/// to touch two features -- so maintenance no longer imports
/// `auth_providers.dart` and the pre-commit allowlist entry that permitted
/// it is gone with it. There is no null case left to handle: a caller with
/// no uid has nothing to ask for.
///
/// autoDispose, same reason as [bikesStreamProvider]: auth-gated
/// Firestore listener, must not outlive the signed-in session.
final bikeStreamProvider =
    StreamProvider.autoDispose.family<Bike, ({String uid, String bikeId})>((
      ref,
      key,
    ) {
      final repo = ref.watch(bikeRepositoryProvider);
      return repo.watch(uid: key.uid, bikeId: key.bikeId);
    });

/// Canonical display name for a vehicleId, looked up from the local Drift
/// catalog. Returns null if the catalog has not hydrated this vehicle yet.
final vehicleDisplayNameProvider =
    FutureProvider.family<String?, String>((ref, vehicleId) async {
      final repo = ref.watch(vehiclesRepositoryProvider);
      final row = await repo.findById(vehicleId);
      if (row == null) return null;
      return VehiclesRepository.displayName(row);
    });

// ---------------------------------------------------------------
// Service data
// ---------------------------------------------------------------

final serviceIntervalRuleProvider =
    FutureProvider.family<ServiceIntervalRule, String>((ref, vehicleId) {
      final repo = ref.watch(serviceIntervalRulesRepositoryProvider);
      return repo.fetch(vehicleId);
    });

/// autoDispose, same reason as [bikesStreamProvider]: auth-gated
/// Firestore listener, must not outlive the signed-in session.
final serviceRecordsStreamProvider =
    StreamProvider.autoDispose.family<List<ServiceRecord>, ({String uid, String bikeId})>((
      ref,
      key,
    ) {
      final repo = ref.watch(serviceRecordsRepositoryProvider);
      return repo.watch(userId: key.uid, bikeId: key.bikeId);
    });

// ---------------------------------------------------------------
// Computed reminder
// ---------------------------------------------------------------

/// The next-due service reminder for a bike, or null if there's
/// nothing left in the schedule to remind about.
///
/// Combines three async sources (bike, service rules, service
/// records) -- written as nested `.when()` rather than a
/// multi-provider combinator package, matching the plain-Riverpod
/// style already established elsewhere in the app (no codegen /
/// extra packages in use).
///
/// Shares its family key shape with the two providers it composes, so the
/// key passes straight through rather than being unpacked and rebuilt.
///
/// purchaseDate: when null (bike added without it), the time-based half of
/// the reminder cannot fire, so this provider returns null in that case
/// rather than fabricating a date.
final nextServiceReminderProvider =
    FutureProvider.family<ServiceReminder?, ({String uid, String bikeId})>((
      ref,
      key,
    ) async {
      final bike = await ref.watch(bikeStreamProvider(key).future);

      // purchaseDate is not collected during Add Bike (D18). Without it the
      // time-based trigger has no anchor. Return null rather than inventing
      // a date -- the user can add purchaseDate later.
      if (bike.purchaseDate == null) return null;

      final rule = await ref.watch(
        serviceIntervalRuleProvider(bike.vehicleId).future,
      );
      final records = await ref.watch(serviceRecordsStreamProvider(key).future);

      final calculator = ref.watch(reminderCalculatorProvider);
      final entry = calculator.nextDueEntry(rule: rule, records: records);
      if (entry == null) return null;

      return calculator.computeReminder(
        entry: entry,
        purchaseDate: bike.purchaseDate!,
        currentOdometerKm: bike.currentOdometer,
      );
    });

// ---------------------------------------------------------------
// Vehicle resolution (T-104)
// ---------------------------------------------------------------

/// Resolves a brand/model/variant/year selection against the local catalog,
/// and records a capture when the answer is unresolved.
///
/// Deliberately a plain Provider rather than a FutureProvider.family keyed on
/// the selection: resolving writes to the database, and a family provider can
/// re-run on invalidation, which would file the same capture twice. Callers ask
/// for a resolution once, when the rider submits.
final vehicleResolutionServiceProvider = Provider<VehicleResolutionService>((
  ref,
) {
  return VehicleResolutionService(
    db: ref.watch(appDatabaseProvider),
    vehicles: ref.watch(vehiclesRepositoryProvider),
    captures: ref.watch(unresolvedCaptureRepositoryProvider),
    resolver: ref.watch(vehicleResolverProvider),
  );
});
