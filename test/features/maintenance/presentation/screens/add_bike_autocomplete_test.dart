// Catalog-backed autocomplete for the Add Bike Stage 1 fields.
//
// Widget tests against a real in-memory catalog and the real T-104
// resolution service: suggestions must discover canonical spellings,
// dependents must clear and refill consistently, and tapping a suggestion
// must never resolve or add a bike by itself.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/bikes/bike_repository.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/maintenance/data/unresolved_capture_repository.dart';
import 'package:mainstnd/features/maintenance/data/vehicle_resolution_service.dart';
import 'package:mainstnd/features/maintenance/data/vehicles_repository.dart';
import 'package:mainstnd/features/maintenance/presentation/providers/maintenance_providers.dart';
import 'package:mainstnd/features/maintenance/presentation/screens/add_bike_screen.dart';

class _FakeFirestore extends Fake implements FirebaseFirestore {}

class _FakeBikeRepo extends BikeRepository {
  _FakeBikeRepo() : super(firestore: _FakeFirestore());
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  Future<void> insertVehicle({
    required String vehicleId,
    required String brand,
    required String model,
    String? variant = 'Standard',
    int productionFrom = 2020,
    int? productionTo,
    double engineDisplacement = 249.0,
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
        buildType: 'LOCAL',
        generation: 'Gen',
        productionFrom: productionFrom,
        productionTo: Value(productionTo),
        market: 'India',
        status: 'current',
        verificationStatus: 'partially_verified',
        source: const <String, dynamic>{'sourceType': 'owner_manual'},
        lastVerified: '2026-09-03',
      ),
    );
  }

  Future<void> seedCatalog() async {
    await insertVehicle(
      vehicleId: 'suzuki_vstrom_sx',
      brand: 'Suzuki',
      model: 'V-Strom SX',
      variant: 'standard',
      productionFrom: 2023,
      engineDisplacement: 249.0,
    );
    await insertVehicle(
      vehicleId: 'suzuki_vstrom_sx_r',
      brand: 'Suzuki',
      model: 'V-Strom SX',
      variant: 'R',
      productionFrom: 2023,
      engineDisplacement: 249.0,
    );
    await insertVehicle(
      vehicleId: 'suzuki_gsx_r1000_a',
      brand: 'Suzuki',
      model: 'GSX-R1000',
      productionFrom: 2020,
      engineDisplacement: 999.0,
    );
    await insertVehicle(
      vehicleId: 'suzuki_gsx_r1000_b',
      brand: 'Suzuki',
      model: 'GSX-R1000',
      productionFrom: 2021,
      engineDisplacement: 1000.0,
    );
    await insertVehicle(
      vehicleId: 'ktm_390_duke',
      brand: 'KTM',
      model: '390 Duke',
      productionFrom: 2020,
      engineDisplacement: 398.63,
    );
    // Same variant in different case, outside the covering range: it must
    // deduplicate the displayed option without disturbing resolution.
    await insertVehicle(
      vehicleId: 'ktm_390_duke_legacy',
      brand: 'KTM',
      model: '390 Duke',
      variant: 'standard',
      productionFrom: 2010,
      productionTo: 2015,
      engineDisplacement: 373.0,
    );
    await insertVehicle(
      vehicleId: 'bajaj_ns200_x',
      brand: 'Bajaj',
      model: 'Pulsar NS200',
      variant: 'X',
      productionFrom: 2022,
      engineDisplacement: 199.5,
    );
    // Invalid production range (end before start): contributes no years.
    await insertVehicle(
      vehicleId: 'zed_z1',
      brand: 'Zed',
      model: 'Z1',
      variant: 'Standard',
      productionFrom: 2025,
      productionTo: 2020,
      engineDisplacement: 100.0,
    );
  }

  Future<void> pumpScreen(WidgetTester tester) async {
    final VehiclesRepository vehicles = VehiclesRepository(db);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          bikeRepositoryProvider.overrideWithValue(_FakeBikeRepo()),
          vehiclesRepositoryProvider.overrideWithValue(vehicles),
          vehicleResolutionServiceProvider.overrideWithValue(
            VehicleResolutionService(
              db: db,
              vehicles: vehicles,
              captures: UnresolvedCaptureRepository(db),
            ),
          ),
        ],
        child: MaterialApp(
          home: AddBikeScreen(
            uid: 'uid-1',
            updateDefaultBikeId: (_) async {},
          ),
        ),
      ),
    );
    // Settles the brand preload as well as the initial frame.
    await tester.pumpAndSettle();
  }

  group('brand', () {
    testWidgets('tapping the empty field shows available brands', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();

      expect(find.text('Suzuki'), findsOneWidget);
      expect(find.text('KTM'), findsOneWidget);
      expect(find.text('Bajaj'), findsOneWidget);
    });

    testWidgets('partial input filters to the canonical brand', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(0), 'suz');
      await tester.pump();

      expect(find.text('Suzuki'), findsOneWidget);
      expect(find.text('KTM'), findsNothing);
      expect(find.text('Bajaj'), findsNothing);
    });

    testWidgets('filtering is case-insensitive', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(0), 'ktm');
      await tester.pump();

      expect(find.text('KTM'), findsOneWidget);
      expect(find.text('Suzuki'), findsNothing);
    });

    testWidgets('selecting fills the canonical name and closes', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(0), 'suz');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
        'Suzuki',
      );
      expect(find.byKey(const ValueKey('suggest-brand-Suzuki')), findsNothing);
    });

    testWidgets('no-results state is shown', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(0), 'zzz');
      await tester.pump();

      expect(find.text('No matches — check the spelling.'), findsOneWidget);
    });
  });

  group('model', () {
    testWidgets('model without a brand shows guidance, not a list', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();

      expect(find.text('Select a brand first.'), findsOneWidget);
      expect(find.text('V-Strom SX'), findsNothing);
      expect(find.text('390 Duke'), findsNothing);
    });

    testWidgets('tapping model after a brand shows only that brand', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();

      expect(find.text('V-Strom SX'), findsOneWidget);
      expect(find.text('GSX-R1000'), findsOneWidget);
      expect(find.text('390 Duke'), findsNothing);
    });

    testWidgets('punctuation and spacing discover the canonical model', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(1), 'v stro');
      await tester.pump();

      expect(find.text('V-Strom SX'), findsOneWidget);
      expect(find.text('GSX-R1000'), findsNothing);
    });

    testWidgets('selecting fills the canonical model spelling', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(1), 'vstrom sx');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-V-Strom SX')));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
        'V-Strom SX',
      );
    });

    testWidgets('changing brand clears model, variant, and displacement', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      // Select Suzuki / V-Strom SX / Standard (autofills 249).
      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-V-Strom SX')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-variant-Standard')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).at(4)).controller!.text,
        '249',
      );

      // Retype the brand: everything below it must go.
      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(0), 'KTM');
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
        isEmpty,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).at(2)).controller!.text,
        isEmpty,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).at(4)).controller!.text,
        isEmpty,
      );
      expect(find.text('Auto-filled from the catalog.'), findsNothing);
    });
  });

  group('variant', () {
    Future<void> selectVStrom(WidgetTester tester) async {
      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-V-Strom SX')));
      await tester.pumpAndSettle();
    }

    testWidgets('tapping shows every variant, names only', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);
      await selectVStrom(tester);

      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();

      expect(find.byKey(const ValueKey('suggest-variant-Standard')), findsOneWidget);
      expect(find.byKey(const ValueKey('suggest-variant-R')), findsOneWidget);
      // Name-only: no displacement anywhere in the list.
      expect(find.text('249'), findsNothing);
      expect(find.text('249.0'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('suggest-scroll-variant')),
          matching: find.textContaining('cc'),
        ),
        findsNothing,
      );
    });

    testWidgets('partial input filters variants', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);
      await selectVStrom(tester);

      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(2), 'sta');
      await tester.pump();

      expect(find.byKey(const ValueKey('suggest-variant-Standard')), findsOneWidget);
      expect(find.byKey(const ValueKey('suggest-variant-R')), findsNothing);
    });

    testWidgets('other brands and models never appear', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);
      await selectVStrom(tester);

      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();

      expect(find.byKey(const ValueKey('suggest-variant-X')), findsNothing);
    });

    testWidgets('selecting commits the canonical name and closes', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);
      await selectVStrom(tester);

      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-variant-R')));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(find.byType(TextField).at(2)).controller!.text,
        'R',
      );
      expect(find.byKey(const ValueKey('suggest-variant-R')), findsNothing);
    });

    testWidgets('equivalent rows deduplicate to one option', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-KTM')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-390 Duke')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();

      // `Standard` and `standard` rows collapse to one deterministic option.
      expect(find.byKey(const ValueKey('suggest-variant-Standard')), findsOneWidget);
    });

    testWidgets('variant without brand and model shows guidance', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();

      expect(find.text('Select a brand and model first.'), findsOneWidget);
      expect(find.byKey(const ValueKey('suggest-variant-Standard')), findsNothing);
    });
  });

  group('displacement', () {
    Future<void> selectVStromStandard(WidgetTester tester) async {
      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-V-Strom SX')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-variant-Standard')));
      await tester.pumpAndSettle();
    }

    testWidgets('unambiguous catalog displacement autofills', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);
      await selectVStromStandard(tester);

      expect(
        tester.widget<TextField>(find.byType(TextField).at(4)).controller!.text,
        '249',
      );
      expect(find.text('Auto-filled from the catalog.'), findsOneWidget);
    });

    testWidgets('conflicting displacements fill nothing', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(1), 'gsx r1000');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-GSX-R1000')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-variant-Standard')));
      await tester.pumpAndSettle();

      // 999.0 vs 1000.0: no guess, no caption, field left for the rider.
      expect(
        tester.widget<TextField>(find.byType(TextField).at(4)).controller!.text,
        isEmpty,
      );
      expect(find.text('Auto-filled from the catalog.'), findsNothing);
    });

    testWidgets('unmatched variant fills nothing', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);
      await selectVStromStandard(tester);
      expect(
        tester.widget<TextField>(find.byType(TextField).at(4)).controller!.text,
        '249',
      );

      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(2), 'ZZZ');
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(find.byType(TextField).at(4)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('manual edits convert the autofill to a user value', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);
      await selectVStromStandard(tester);
      expect(find.text('Auto-filled from the catalog.'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(4), '250');
      await tester.pump();

      expect(
        tester.widget<TextField>(find.byType(TextField).at(4)).controller!.text,
        '250',
      );
      expect(find.text('Auto-filled from the catalog.'), findsNothing);
    });

    testWidgets('checked I-don\'t-know blocks autofill and keeps null semantics', (
      tester,
    ) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-V-Strom SX')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-variant-Standard')));
      await tester.pumpAndSettle();

      // Checked box wins over the unambiguous 249: nothing filled.
      expect(
        tester.widget<TextField>(find.byType(TextField).at(4)).controller!.text,
        isEmpty,
      );
      // Null displacement still resolves through the real T-104 service.
      await tester.tap(find.byType(TextField).at(3));
      await tester.pump();
      await tester.tap(
        find.byKey(ValueKey('suggest-year-${DateTime.now().year}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Identify Bike'));
      await tester.pumpAndSettle();
      expect(find.text('Bike Identified'), findsOneWidget);
    });
  });

  group('year', () {
    testWidgets('year starts blank', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      expect(
        tester.widget<TextField>(find.byType(TextField).at(3)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('a selected year resolves through the T-104 flow', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-V-Strom SX')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-variant-Standard')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(3));
      await tester.pump();
      await tester.tap(
        find.byKey(ValueKey('suggest-year-${DateTime.now().year}')),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).at(3)).controller!.text,
        DateTime.now().year.toString(),
      );
      await tester.tap(find.text('Identify Bike'));
      await tester.pumpAndSettle();

      expect(find.text('Bike Identified'), findsOneWidget);
    });

    testWidgets('year opens with no selection and selects nothing', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(3));
      await tester.pump();

      expect(
        find.text('Select a brand, model, and variant first.'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).at(3)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('closed and open ranges combine in the list', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-KTM')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-390 Duke')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-variant-Standard')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(3));
      await tester.pump();

      // Legacy 2010-2015 plus open-ended 2020-present, deduplicated.
      expect(find.byKey(const ValueKey('suggest-year-2010')), findsOneWidget);
      expect(find.byKey(const ValueKey('suggest-year-2015')), findsOneWidget);
      expect(find.byKey(const ValueKey('suggest-year-2016')), findsNothing);
      expect(find.byKey(const ValueKey('suggest-year-2020')), findsOneWidget);
      expect(
        find.byKey(ValueKey('suggest-year-${DateTime.now().year}')),
        findsOneWidget,
      );
    });

    testWidgets('changing the variant clears the selected year', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-V-Strom SX')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-variant-Standard')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(3));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-year-2024')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).at(3)).controller!.text,
        '2024',
      );

      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();
      // Clearing the committed variant redisplays every option.
      await tester.enterText(find.byType(TextField).at(2), '');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-variant-R')));
      await tester.pumpAndSettle();

      // Year cleared with the variant change, even though R covers 2024.
      expect(
        tester.widget<TextField>(find.byType(TextField).at(3)).controller!.text,
        isEmpty,
      );
      // ...while the R range regenerates underneath for the next pick.
      await tester.tap(find.byType(TextField).at(3));
      await tester.pump();
      expect(find.byKey(const ValueKey('suggest-year-2024')), findsOneWidget);
    });

    testWidgets('a selection with no valid range shows guidance', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Zed')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-Z1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-variant-Standard')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(3));
      await tester.pump();

      expect(
        find.text('No production years available for this selection.'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).at(3)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('an empty year keeps existing validation', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      // Brand and model selected, year left blank: no silent current-year
      // substitution -- the empty year reaches the resolver as invalid.
      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-V-Strom SX')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Identify Bike'));
      await tester.pumpAndSettle();

      expect(find.text('Bike Identified'), findsNothing);
      expect(find.textContaining("couldn't safely identify"), findsOneWidget);
    });
  });

  group('resolution and form behavior', () {
    testWidgets('suggestion taps alone never resolve', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-V-Strom SX')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-variant-Standard')));
      await tester.pumpAndSettle();

      expect(find.text('Bike Identified'), findsNothing);

      await tester.tap(find.byType(TextField).at(3));
      await tester.pump();
      await tester.tap(
        find.byKey(ValueKey('suggest-year-${DateTime.now().year}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Identify Bike'));
      await tester.pumpAndSettle();
      expect(find.text('Bike Identified'), findsOneWidget);
    });

    testWidgets('identify with empty fields keeps existing validation', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.text('Identify Bike'));
      await tester.pumpAndSettle();

      expect(find.textContaining("couldn't safely identify"), findsOneWidget);
    });
  });

  group('dropdown behavior', () {
    testWidgets('tapping outside dismisses without clearing text', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(0), 'suz');
      await tester.pump();
      expect(find.text('Suzuki'), findsOneWidget);

      await tester.tap(find.text('Identify your bike'));
      await tester.pump();

      expect(find.text('Suzuki'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
        'suz',
      );
    });

    testWidgets('moving focus closes the previous list', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      expect(find.text('Suzuki'), findsOneWidget);

      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();

      expect(find.text('Suzuki'), findsNothing);
    });

    testWidgets('variant list sits below its field', (tester) async {
      await seedCatalog();
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-brand-Suzuki')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('suggest-model-V-Strom SX')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(2));
      await tester.pump();

      final RenderBox fieldBox =
          tester.renderObject(find.byType(TextField).at(2));
      final double fieldBottom =
          fieldBox.localToGlobal(Offset(0, fieldBox.size.height)).dy;
      final double optionTop = tester
          .getTopLeft(find.byKey(const ValueKey('suggest-variant-Standard')))
          .dy;
      expect(optionTop, greaterThanOrEqualTo(fieldBottom));
    });

    testWidgets('a long brand list scrolls inside its box', (tester) async {
      for (int i = 0; i < 30; i++) {
        await insertVehicle(
          vehicleId: 'brand-$i',
          brand: 'Brand-$i',
          model: 'M$i',
        );
      }
      await pumpScreen(tester);

      await tester.tap(find.byType(TextField).at(0));
      await tester.pump();

      // The box caps its height instead of growing with the list...
      final RenderBox box = tester.renderObject(
        find.byKey(const ValueKey('suggest-scroll-brand')),
      );
      expect(box.size.height, lessThanOrEqualTo(208.0));
      // ...so late options start off-screen...
      expect(
        tester.getTopLeft(find.text('Brand-29')).dy,
        greaterThan(600.0),
      );

      await tester.drag(
        find.byKey(const ValueKey('suggest-scroll-brand')),
        const Offset(0, -2000),
      );
      await tester.pumpAndSettle();

      // ...and scroll into view.
      expect(
        tester.getTopLeft(find.text('Brand-29')).dy,
        lessThan(600.0),
      );
    });
  });
}
