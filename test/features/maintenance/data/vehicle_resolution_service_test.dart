// T-104 Sections 11 and 12 -- the caller that records captures, end to end
// against a real database and a real resolver. No mocks, and no fake clock
// beyond the one function the service already takes.

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/maintenance/data/unresolved_capture_repository.dart';
import 'package:mainstnd/features/maintenance/data/vehicle_resolution_service.dart';
import 'package:mainstnd/features/maintenance/data/vehicles_repository.dart';
import 'package:mainstnd/features/maintenance/domain/models/vehicle_candidate.dart';
import 'package:mainstnd/features/maintenance/domain/vehicle_resolver.dart';

/// Fixed so "current calendar year" is 2026 in every case below.
DateTime fixedNow() => DateTime(2026, 9, 5, 11, 30);

void main() {
  late AppDatabase db;
  late UnresolvedCaptureRepository captures;
  late VehicleResolutionService service;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    captures = UnresolvedCaptureRepository(db);
    service = VehicleResolutionService(
      db: db,
      vehicles: VehiclesRepository(db),
      captures: captures,
      clock: fixedNow,
    );
  });

  tearDown(() => db.close());

  Future<void> insertVehicle({
    required String vehicleId,
    String brand = 'KTM',
    String model = '390 Duke',
    String? variant = 'Standard',
    int productionFrom = 2020,
    int? productionTo,
    double engineDisplacement = 398.63,
  }) {
    return db.into(db.vehicles).insert(
      VehiclesCompanion.insert(
        vehicleId: vehicleId,
        brand: brand,
        model: model,
        variant: Value(variant),
        category: 'motorcycle',
        engineDisplacement: engineDisplacement,
        fuelType: 'petrol',
        emissionStandard: 'BS6_PHASE_2',
        buildType: 'CKD',
        generation: '399cc Generation',
        productionFrom: productionFrom,
        productionTo: Value(productionTo),
        market: 'India',
        status: 'current',
        verificationStatus: 'needs_review',
        source: const <String, dynamic>{'sourceType': 'owner_manual'},
        lastVerified: '2026-08-16',
      ),
    );
  }

  VehicleQuery query({
    String? brand = 'KTM',
    String? model = '390 Duke',
    String? variant,
    int year = 2024,
    double? cc,
  }) {
    return VehicleQuery(
      brand: brand,
      model: model,
      variant: variant,
      selectedYear: year,
      selectedDisplacement: cc,
    );
  }

  test('a resolved selection writes no capture', () async {
    await insertVehicle(vehicleId: 'ktm_390_duke_399');

    final VehicleResolutionOutcome outcome = await service.resolveAndCapture(
      query(),
    );

    expect(outcome.resolution.status, VehicleResolutionStatus.resolved);
    expect(outcome.resolution.vehicleId, 'ktm_390_duke_399');
    expect(outcome.captureId, isNull);
    expect(await captures.all(), isEmpty);
  });

  test('an unresolved selection writes one capture, as selected', () async {
    // A populated catalog that simply does not carry this bike.
    await insertVehicle(vehicleId: 'ktm_390_duke_399');

    final VehicleResolutionOutcome outcome = await service.resolveAndCapture(
      query(brand: '  Ola ', model: 'Roadster X'),
    );

    expect(outcome.resolution.isUnresolved, isTrue);
    expect(outcome.captureId, isNotNull);

    final List<UnresolvedBikeCaptureRow> rows = await captures.all();
    final UnresolvedBikeCaptureRow row = rows.single;
    expect(row.id, outcome.captureId);
    expect(row.status, captureStatusUnresolved);
    // Section 11: the rider's brand survives even though the catalog has
    // never heard of it.
    expect(row.brand, 'Ola');
    expect(row.model, 'Roadster X');
    expect(row.variant, standardVariant);
    expect(row.requestedVariant, isNull);
    expect(row.selectedYear, 2024);
    expect(row.displacement, isNull);
    expect(row.vehicleId, isNull);
    expect(row.resolvedAt, isNull);
  });

  test('a fallback capture keeps Standard and the request', () async {
    // Touring does not exist at all, so Section 2 falls back to Standard --
    // which this catalog stopped building in 2021, so 2024 is unresolved.
    await insertVehicle(
      vehicleId: 'ktm_390_duke_399',
      productionFrom: 2020,
      productionTo: 2021,
    );

    final VehicleResolutionOutcome outcome = await service.resolveAndCapture(
      query(variant: 'Touring'),
    );

    expect(outcome.resolution.isUnresolved, isTrue);
    final UnresolvedBikeCaptureRow row = (await captures.all()).single;
    expect(row.variant, standardVariant);
    expect(row.requestedVariant, 'Touring');
  });

  test('a data integrity failure writes nothing and mutates nothing', () async {
    await insertVehicle(vehicleId: 'ktm_390_duke_399');

    // 2027 is in the future against the fixed clock.
    final VehicleResolutionOutcome outcome = await service.resolveAndCapture(
      query(year: 2027),
    );

    expect(
      outcome.resolution.status,
      VehicleResolutionStatus.dataIntegrityFailure,
    );
    expect(outcome.resolution.vehicleId, isNull);
    expect(outcome.captureId, isNull);
    expect(await captures.all(), isEmpty);
    // Section 10: the catalog is left exactly as it was.
    expect(await db.select(db.vehicles).get(), hasLength(1));
  });

  test('a blank brand never reaches the database', () async {
    // Proof without a mock, and without a second database: the one table the
    // service would have to read is taken away, so a read throws "no such
    // table" instead of returning. The capture table is left in place, which
    // is what makes the "and nothing was written" assertion below meaningful.
    await db.customStatement('DROP TABLE vehicles');

    final VehicleResolutionOutcome outcome = await service.resolveAndCapture(
      query(brand: '   '),
    );

    expect(
      outcome.resolution.status,
      VehicleResolutionStatus.dataIntegrityFailure,
    );
    expect(outcome.captureId, isNull);
    expect(await captures.all(), isEmpty);
  });

  test('the displacement options come back with the outcome', () async {
    // Two groups, and a winner, so the options are visible on a resolved
    // outcome rather than only on a failing one.
    await insertVehicle(vehicleId: 'ktm_373', engineDisplacement: 373.2);
    await insertVehicle(vehicleId: 'ktm_399', productionFrom: 2024);

    final VehicleResolutionOutcome outcome = await service.resolveAndCapture(
      query(),
    );

    expect(outcome.resolution.vehicleId, 'ktm_399');
    final Iterable<double> representatives = outcome.displacementOptions.map(
      (DisplacementGroup g) => g.representative,
    );
    expect(representatives, <double>[373.2, 398.63]);
  });

  Future<int> captureOla() async {
    final VehicleResolutionOutcome outcome = await service.resolveAndCapture(
      query(brand: 'Ola', model: 'Roadster X'),
    );
    expect(outcome.resolution.isUnresolved, isTrue);
    return outcome.captureId!;
  }

  /// The reference-data refresh that makes the captured bike resolvable.
  Future<void> hydrateOla() => insertVehicle(
    vehicleId: 'ola_roadster_x',
    brand: 'Ola',
    model: 'Roadster X',
  );

  test('an explicit retry resolves the same capture in place', () async {
    final int id = await captureOla();
    await hydrateOla();

    final VehicleResolution resolution = await service.retry(id);

    expect(resolution.vehicleId, 'ola_roadster_x');
    // Section 12: updated, never replaced.
    final UnresolvedBikeCaptureRow row = (await captures.all()).single;
    expect(row.id, id);
    expect(row.status, captureStatusResolved);
    expect(row.vehicleId, 'ola_roadster_x');
    expect(row.resolvedAt, fixedNow());
    expect(row.brand, 'Ola');
    expect(row.model, 'Roadster X');
    expect(row.variant, standardVariant);
    expect(row.selectedYear, 2024);
  });

  test('a retry that still cannot resolve changes nothing', () async {
    final int id = await captureOla();

    final VehicleResolution resolution = await service.retry(id);

    expect(resolution.isUnresolved, isTrue);
    final UnresolvedBikeCaptureRow row = (await captures.all()).single;
    expect(row.id, id);
    expect(row.status, captureStatusUnresolved);
    expect(row.vehicleId, isNull);
    expect(row.resolvedAt, isNull);
  });

  test('hydrating the catalog does not resolve a capture by itself', () async {
    final int id = await captureOla();

    await hydrateOla();

    // Section 12: no automatic retry exists, so the capture is still
    // unresolved until something asks for it.
    expect((await captures.find(id))!.status, captureStatusUnresolved);
    expect((await service.retry(id)).isResolved, isTrue);
  });

  test('a resolved capture is not re-resolved by a later refresh', () async {
    final int id = await captureOla();
    await hydrateOla();
    await service.retry(id);

    // A second Ola row lands, and the capture is asked again anyway.
    await insertVehicle(
      vehicleId: 'ola_roadster_x_gen2',
      brand: 'Ola',
      model: 'Roadster X',
      productionFrom: 2024,
    );
    await expectLater(service.retry(id), throwsStateError);

    expect((await captures.find(id))!.vehicleId, 'ola_roadster_x');
  });

  test('retry refuses a capture that does not exist', () async {
    await expectLater(service.retry(404), throwsStateError);
  });
}
