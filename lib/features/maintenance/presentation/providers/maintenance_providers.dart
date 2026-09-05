import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_provider.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/bike_summary.dart';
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

final bikeSummaryRepositoryProvider = Provider<BikeSummaryRepository>((ref) {
  return BikeSummaryRepository();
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
// Bike (placeholder — see BikeSummary's doc comment)
// ---------------------------------------------------------------

/// Streams `users/{uid}/bikes/{bikeId}`, keyed by bikeId.
///
/// Depends on [currentUserProvider] for the uid rather than taking it
/// as a parameter — if there's no signed-in user, this yields an
/// empty stream (no events) rather than throwing, since "not signed
/// in" isn't a per-bike error, it's a whole-app state UI should
/// handle elsewhere (see userProfileBootstrapProvider's doc comment
/// in auth_providers.dart for the established pattern of watching
/// authStateChangesProvider at the app root).
final bikeSummaryStreamProvider = StreamProvider.family<BikeSummary, String>((
  ref,
  bikeId,
) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();

  final repo = ref.watch(bikeSummaryRepositoryProvider);
  return repo.watch(userId: user.uid, bikeId: bikeId);
});

// ---------------------------------------------------------------
// Service data
// ---------------------------------------------------------------

final serviceIntervalRuleProvider =
    FutureProvider.family<ServiceIntervalRule, String>((ref, vehicleId) {
      final repo = ref.watch(serviceIntervalRulesRepositoryProvider);
      return repo.fetch(vehicleId);
    });

final serviceRecordsStreamProvider =
    StreamProvider.family<List<ServiceRecord>, String>((ref, bikeId) {
      final user = ref.watch(currentUserProvider);
      if (user == null) return const Stream.empty();

      final repo = ref.watch(serviceRecordsRepositoryProvider);
      return repo.watch(userId: user.uid, bikeId: bikeId);
    });

// ---------------------------------------------------------------
// Computed reminder
// ---------------------------------------------------------------

/// The next-due service reminder for a bike, or null if there's
/// nothing left in the schedule to remind about.
///
/// Combines three async sources (bike, service rules, service
/// records) — written as nested `.when()` rather than a
/// multi-provider combinator package, matching the plain-Riverpod
/// style already established in auth_providers.dart (no codegen /
/// extra packages observed there).
final nextServiceReminderProvider =
    FutureProvider.family<ServiceReminder?, String>((ref, bikeId) async {
      final bike = await ref.watch(bikeSummaryStreamProvider(bikeId).future);
      final rule = await ref.watch(
        serviceIntervalRuleProvider(bike.vehicleId).future,
      );
      final records = await ref.watch(
        serviceRecordsStreamProvider(bikeId).future,
      );

      final calculator = ref.watch(reminderCalculatorProvider);
      final entry = calculator.nextDueEntry(rule: rule, records: records);
      if (entry == null) return null;

      return calculator.computeReminder(
        entry: entry,
        purchaseDate: bike.purchaseDate,
        currentOdometerKm: bike.currentOdometerKm,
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
    vehicles: ref.watch(vehiclesRepositoryProvider),
    captures: ref.watch(unresolvedCaptureRepositoryProvider),
    resolver: ref.watch(vehicleResolverProvider),
  );
});
