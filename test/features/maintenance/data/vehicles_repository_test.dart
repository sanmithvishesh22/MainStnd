// T-104 -- VehiclesRepository against a real database.
//
// In-memory rather than a temp file: nothing here tests persistence across a
// restart, which is the only reason app_database_test.dart pays for a file. No
// mocks anywhere, matching the convention T-101 set.
//
// The fixture is the seeded KTM row's shape, so the mapping is exercised
// against the columns the real dataset actually populates.

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/maintenance/data/vehicles_repository.dart';
import 'package:mainstnd/features/maintenance/domain/models/vehicle_candidate.dart';

void main() {
  late AppDatabase db;
  late VehiclesRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = VehiclesRepository(db);
  });

  tearDown(() => db.close());

  Future<void> insertVehicle({
    required String vehicleId,
    String brand = 'KTM',
    String model = '390 Duke',
    String? variant = 'Standard',
    int productionFrom = 2024,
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

  test('brand and model match case-insensitively on trimmed values', () async {
    await insertVehicle(vehicleId: 'ktm_390_duke_399');

    expect(
      await repository.candidatesFor(brand: 'ktm ', model: '  390 duke'),
      hasLength(1),
    );
  });

  test('the mapping keeps exactly the seven fields the domain sees', () async {
    await insertVehicle(
      vehicleId: 'ktm_390_duke_399',
      productionFrom: 2024,
      productionTo: 2026,
    );

    final List<VehicleCandidate> candidates = await repository.candidatesFor(
      brand: 'KTM',
      model: '390 Duke',
    );
    final VehicleCandidate candidate = candidates.single;
    expect(candidate.vehicleId, 'ktm_390_duke_399');
    expect(candidate.brand, 'KTM');
    expect(candidate.model, '390 Duke');
    expect(candidate.variant, 'Standard');
    expect(candidate.productionFrom, 2024);
    expect(candidate.productionTo, 2026);
    expect(candidate.engineDisplacement, 398.63);
  });

  test('a null catalog variant survives the mapping as null', () async {
    // The resolver reads null as Standard; the repository does not decide that.
    await insertVehicle(vehicleId: 'ktm_no_variant', variant: null);

    final List<VehicleCandidate> candidates = await repository.candidatesFor(
      brand: 'KTM',
      model: '390 Duke',
    );
    expect(candidates.single.variant, isNull);
  });

  test('the whole brand-and-model slice comes back, unnarrowed', () async {
    // Section 2 asks whether a variant exists across all years, and Section 6
    // groups over the applicable set, so neither year nor variant is filtered
    // in SQL.
    await insertVehicle(vehicleId: 'ktm_a', productionFrom: 2017);
    await insertVehicle(vehicleId: 'ktm_b', variant: 'R', productionFrom: 2024);
    await insertVehicle(
      vehicleId: 'ktm_c',
      engineDisplacement: 373.2,
      productionFrom: 2013,
      productionTo: 2016,
    );

    final List<VehicleCandidate> candidates = await repository.candidatesFor(
      brand: 'KTM',
      model: '390 Duke',
    );
    expect(
      candidates.map((VehicleCandidate c) => c.vehicleId),
      containsAll(<String>['ktm_a', 'ktm_b', 'ktm_c']),
    );
  });

  test('a brand or model the catalog does not carry returns empty', () async {
    await insertVehicle(vehicleId: 'ktm_390_duke_399');

    expect(
      await repository.candidatesFor(brand: 'Yamaha', model: '390 Duke'),
      isEmpty,
    );
    // A substituted token is a different model, spaced or not.
    expect(
      await repository.candidatesFor(brand: 'KTM', model: '390 Adventure'),
      isEmpty,
    );
  });

  test('a whitespace-joined model comes back from the query', () async {
    // Same rule as the resolver: '390Duke' is '390 Duke' written without
    // the space, so the row must survive the read.
    await insertVehicle(vehicleId: 'ktm_390_duke_399');

    final List<VehicleCandidate> candidates = await repository.candidatesFor(
      brand: 'KTM',
      model: '390Duke',
    );
    expect(candidates.single.vehicleId, 'ktm_390_duke_399');
  });

  test('a reordered model still comes back from the query', () async {
    // The locked token-order rule has to hold here and not only in the
    // resolver: the model is no longer narrowed in SQL, so a reordered model
    // must survive the read rather than be lost before the resolver sees it.
    await insertVehicle(vehicleId: 'ktm_390_duke_399');
    await insertVehicle(
      vehicleId: 'ktm_adventure_390',
      model: 'Adventure 390',
    );
    await insertVehicle(
      vehicleId: 'bajaj_pulsar_ns200',
      brand: 'Bajaj',
      model: 'Pulsar NS200',
    );

    final List<VehicleCandidate> candidates = await repository.candidatesFor(
      brand: 'KTM',
      model: 'Duke 390',
    );
    // Widening the query to the brand must not widen the answer: the other KTM
    // model and the other brand both stay out.
    expect(candidates.single.vehicleId, 'ktm_390_duke_399');
  });
}
