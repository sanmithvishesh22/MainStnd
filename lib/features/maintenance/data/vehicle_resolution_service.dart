// T-104 Section 11 -- the caller that records the capture.
// ignore_for_file: prefer_initializing_formals
// The resolver is pure and knows nothing about the database; the repositories
// are dumb and decide nothing. This is the one place that joins them, which is
// also the only place a capture is ever created, and it is where the clock
// lives: the domain takes "current calendar year" as an int precisely so that
// the time-dependent part stays here, in infrastructure, injectable in one
// line and with no abstraction.
//
// dataIntegrityFailure returns straight through with no write of any kind, and
// a blank brand or model does not even reach the database.

import '../../../core/database/app_database.dart';
import '../domain/models/vehicle_candidate.dart';
import '../domain/vehicle_resolver.dart';
import 'unresolved_capture_repository.dart';
import 'vehicles_repository.dart';

/// One resolution attempt: the closed result, plus what it caused.
class VehicleResolutionOutcome {
  const VehicleResolutionOutcome({
    required this.resolution,
    this.captureId,
    this.displacementOptions = const <DisplacementGroup>[],
  });

  final VehicleResolution resolution;

  /// The capture written for an unresolved outcome. Null on every other
  /// outcome, because no other outcome writes one.
  final int? captureId;

  /// Section 6's deduplicated options for this selection, computed off the same
  /// candidate read. Empty when there is nothing to ask about.
  final List<DisplacementGroup> displacementOptions;
}

/// Resolves a selection and, when the answer is unresolved, records it.
class VehicleResolutionService {
  VehicleResolutionService({
    required AppDatabase db,
    required VehiclesRepository vehicles,
    required UnresolvedCaptureRepository captures,
    VehicleResolver resolver = const VehicleResolver(),
    DateTime Function() clock = DateTime.now,
  }) : _db = db,
       _vehicles = vehicles,
       _captures = captures,
       _resolver = resolver,
       _clock = clock;

  final AppDatabase _db;
  final VehiclesRepository _vehicles;
  final UnresolvedCaptureRepository _captures;
  final VehicleResolver _resolver;
  final DateTime Function() _clock;

  /// Resolves [query], writing a capture if and only if the answer is
  /// unresolved.
  Future<VehicleResolutionOutcome> resolveAndCapture(VehicleQuery query) async {
    final List<VehicleCandidate> candidates = await _candidatesFor(query);
    final int currentYear = _clock().year;
    final VehicleResolution resolution = _resolver.resolve(
      query: query,
      candidates: candidates,
      currentYear: currentYear,
    );
    final List<DisplacementGroup> options = _resolver.displacementGroups(
      query: query,
      candidates: candidates,
      currentYear: currentYear,
    );

    if (!resolution.isUnresolved) {
      // resolved needs nothing stored here, and dataIntegrityFailure must
      // touch nothing at all.
      return VehicleResolutionOutcome(
        resolution: resolution,
        displacementOptions: options,
      );
    }

    // Section 11. The variant is recomputed rather than guessed: the same rule
    // that chose it during resolution decides what gets stored, and the
    // fallback's original request is preserved alongside it.
    final VariantResolution variant = _resolver.resolveVariant(
      requested: query.variant,
      brandModelCandidates: candidates,
    );
    final int captureId = await _db.runRiderWrite(
      () => _captures.create(
        brand: (query.brand ?? '').trim(),
        model: (query.model ?? '').trim(),
        variant: variant.variant,
        requestedVariant: variant.requestedVariant,
        selectedYear: query.selectedYear,
        displacement: query.selectedDisplacement,
      ),
    );
    return VehicleResolutionOutcome(
      resolution: resolution,
      captureId: captureId,
      displacementOptions: options,
    );
  }

  /// Section 12's explicit retry. Never called automatically, and never called
  /// by hydration -- there is no wiring for that anywhere.
  ///
  /// On success the existing capture is updated in place. On any other outcome
  /// the capture is left exactly as it was, and no second capture is created.
  Future<VehicleResolution> retry(int captureId) async {
    final UnresolvedBikeCaptureRow? row = await _captures.find(captureId);
    if (row == null) {
      throw StateError('No unresolved capture with id $captureId');
    }
    final List<VehicleCandidate> candidates = await _vehicles.candidatesFor(
      brand: row.brand,
      model: row.model,
    );
    final VehicleResolution resolution = _resolver.resolve(
      query: VehicleQuery(
        brand: row.brand,
        model: row.model,
        // The rider's original intent, not the fallback's outcome: a variant
        // that has since landed in the catalog should win on retry.
        variant: row.requestedVariant ?? row.variant,
        selectedYear: row.selectedYear,
        selectedDisplacement: row.displacement,
      ),
      candidates: candidates,
      currentYear: _clock().year,
    );
    if (resolution.isResolved) {
      await _db.runRiderWrite(
        () => _captures.markResolved(
          captureId: captureId,
          vehicleId: resolution.vehicleId!,
          resolvedAt: _clock(),
        ),
      );
    }
    return resolution;
  }

  Future<List<VehicleCandidate>> _candidatesFor(VehicleQuery query) async {
    final String brand = (query.brand ?? '').trim();
    final String model = (query.model ?? '').trim();
    // Nothing to look up, and nothing to read: a blank brand or model is a
    // dataIntegrityFailure that never touches the database.
    if (brand.isEmpty || model.isEmpty) return const <VehicleCandidate>[];
    return _vehicles.candidatesFor(brand: brand, model: model);
  }
}
