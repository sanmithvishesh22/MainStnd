import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_provider.dart';
import '../../../../core/bikes/bike_repository.dart';
import '../../../../core/sync/sync_drain_coordinator.dart';
import '../../data/service_interval_rules_repository.dart';
import '../../data/service_record_repository.dart';
import '../../data/service_records_repository.dart';
import '../../data/document_repository.dart';
import '../../domain/maintenance_failure.dart';
import '../../data/warranty_rules_repository.dart';
import '../../data/unresolved_capture_repository.dart';
import '../../data/vehicle_resolution_service.dart';
import '../../data/vehicles_repository.dart';
import '../../domain/models/service_interval_rule.dart';
import '../../domain/models/service_record.dart';
import '../../domain/models/vehicle_document.dart';
import '../../domain/models/warranty_rule.dart';
import '../../domain/warranty_status.dart';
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

/// Local-first service-record writes (T-305). Same trigger seam as the
/// fill-up repository: the shared app-scoped [syncTriggerProvider].
final serviceRecordRepositoryProvider = Provider<ServiceRecordRepository>((
  ref,
) {
  return ServiceRecordRepository(
    ref.watch(appDatabaseProvider),
    onSyncEnqueued: ref.read(syncTriggerProvider).requestDrain,
  );
});

/// Local-first document writes (T-311). Same trigger seam as the
/// fill-up and service repositories: the shared app-scoped
/// [syncTriggerProvider].
final documentRepositoryProvider = Provider<DocumentRepository>((ref) {
  return DocumentRepository(
    ref.watch(appDatabaseProvider),
    onSyncEnqueued: ref.read(syncTriggerProvider).requestDrain,
  );
});

/// Warranty rule covering a vehicle (T-306).
///
/// Throws [WarrantyRuleFailure] — never null — when the vehicle is
/// unknown or its brand has no rule. Loud by design: a missing answer
/// here is a data defect, not an empty state. T-308 maps these throws
/// to its explicit unknown UI.
final warrantyRuleProvider =
    FutureProvider.family<WarrantyRule, String>((ref, vehicleId) {
      final repo = WarrantyRulesRepository(ref.watch(appDatabaseProvider));
      return repo.fetchForVehicleId(vehicleId);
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

/// autoDispose: the subscription is per signed-in session like the other
/// auth-scoped providers, so it never outlives a sign-out.
///
/// T-305: streams the LOCAL service-records table (not Firestore), so
/// history — including offline writes not yet pushed — is readable with
/// no network. Pulled remote rows land in the same table, so this is
/// the merged local+remote view.
final serviceRecordsStreamProvider =
    StreamProvider.autoDispose.family<List<ServiceRecord>, ({String uid, String bikeId})>((
      ref,
      key,
    ) {
      final repo = ref.watch(serviceRecordRepositoryProvider);
      return repo.watchByBike(key.bikeId);
    });

/// autoDispose: the subscription is per signed-in session like the other
/// auth-scoped providers, so it never outlives a sign-out.
///
/// T-311: streams the LOCAL rider-documents table (not Firestore), so
/// documents — including offline writes not yet pushed — are readable
/// with no network. Pulled remote rows land in the same table.
final documentsStreamProvider =
    StreamProvider.autoDispose.family<List<VehicleDocument>, ({String uid, String bikeId})>((
      ref,
      key,
    ) {
      final repo = ref.watch(documentRepositoryProvider);
      return repo.watchByBike(key.bikeId);
    });

// ---------------------------------------------------------------
// Computed reminder
// ---------------------------------------------------------------

/// The next-due service status for a bike: evaluated, unknown, or an
/// error — never a silent empty.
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
/// Unresolved vehicle or missing reference rules yield explicit
/// [ServiceUnknown] (T-307) — the `no-service-rules-for-vehicle`
/// failure is mapped here, everything else rethrows as a genuine
/// error. A null reminder inside [ServiceKnown] means evaluated with
/// nothing further: no anchor at all (no relevant history and no
/// purchase date — T-314 owns the estimated variant) or nothing left
/// in the schedule.
final nextServiceReminderProvider =
    FutureProvider.family<ServiceStatus, ({String uid, String bikeId})>((
      ref,
      key,
    ) async {
      final bike = await ref.watch(bikeStreamProvider(key).future);

      late final ServiceIntervalRule rule;
      try {
        rule = await ref.watch(
          serviceIntervalRuleProvider(bike.vehicleId).future,
        );
      } on MaintenanceFailure catch (e) {
        if (e.code == 'no-service-rules-for-vehicle') {
          return const ServiceUnknown();
        }
        rethrow;
      }
      final records = await ref.watch(serviceRecordsStreamProvider(key).future);

      final calculator = ref.watch(reminderCalculatorProvider);
      final entry = calculator.nextDueEntry(
        rule: rule,
        records: records,
        initialOdometerKm: bike.initialOdometer,
      );
      if (entry == null) return const ServiceKnown(null);

      return ServiceKnown(
        calculator.computeStatus(
          entry: entry,
          records: records,
          purchaseDate: bike.purchaseDate,
          currentOdometerKm: bike.currentOdometer,
          initialOdometerKm: bike.initialOdometer,
        ),
      );
    });

// ---------------------------------------------------------------
// Warranty status (T-308)
// ---------------------------------------------------------------

/// Warranty evaluation for a bike, composed read-only from finished
/// pieces: the bike (purchase date, odometer), the T-307 service
/// status (missed-service risk input), and the T-306 warranty rule.
///
/// [WarrantyInfo.unknown] is returned — never thrown — when the rule
/// is missing/unresolvable or the bike carries no purchase date, so
/// the UI renders explicit unknown copy. Genuine errors (anything but
/// the two warranty lookup failures) rethrow. Deterministic, reactive
/// (every input is watched), offline-safe (every input is local), and
/// live: a corrected rule recomputes on the next evaluation with no
/// snapshots anywhere.
class WarrantyInfo {
  const WarrantyInfo({required this.status, this.rule});

  final WarrantyStatus status;
  final WarrantyRule? rule;
}

final warrantyStatusProvider =
    FutureProvider.family<WarrantyInfo, ({String uid, String bikeId})>((
      ref,
      key,
    ) async {
      final bike = await ref.watch(bikeStreamProvider(key).future);
      final serviceStatus = await ref.watch(
        nextServiceReminderProvider(key).future,
      );

      WarrantyRule? rule;
      try {
        rule = await ref.watch(
          warrantyRuleProvider(bike.vehicleId).future,
        );
      } on WarrantyRuleFailure {
        // Unresolved vehicle or brand without a rule: explicit
        // unknown, matching the T-307 unknown semantics.
        return const WarrantyInfo(
          status: WarrantyStatus(
            coverage: WarrantyCoverage.unknown,
            missedServiceRisk: false,
          ),
        );
      }

      final reminder = serviceStatus is ServiceKnown
          ? serviceStatus.reminder
          : null;
      return WarrantyInfo(
        status: computeWarrantyStatus(
          rule: rule!,
          purchaseDate: bike.purchaseDate,
          currentOdometerKm: bike.currentOdometer,
          reminder: reminder,
        ),
        rule: rule,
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
