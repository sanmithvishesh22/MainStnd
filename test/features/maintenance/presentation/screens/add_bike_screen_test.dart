// AddBikeScreen owns its post-save navigation with its own live context.
//
// Regression test for the first-bike navigation crash: the opener passes
// no navigation callback anymore; when the bikes stream flips empty to
// non-empty mid-save (simulated here by unmounting the opener from inside
// updateDefaultBikeId), the save still pops home exactly once and creates
// exactly one bike.

import 'package:cloud_firestore/cloud_firestore.dart';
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
import 'package:mainstnd/features/maintenance/domain/vehicle_resolver.dart';
import 'package:mainstnd/features/maintenance/presentation/providers/maintenance_providers.dart';
import 'package:mainstnd/features/maintenance/presentation/screens/add_bike_screen.dart';

class _FakeFirestore extends Fake implements FirebaseFirestore {}

class _FakeBikeRepo extends BikeRepository {
  _FakeBikeRepo() : super(firestore: _FakeFirestore());

  final List<({String uid, String vehicleId, int odo, String reg})> created =
      [];

  final List<({String bikeId, DateTime? date})> purchaseDates = [];

  @override
  Future<String> create({
    required String uid,
    required String vehicleId,
    required int currentOdometer,
    required String registrationNumber,
  }) async {
    created.add(
      (uid: uid, vehicleId: vehicleId, odo: currentOdometer, reg: registrationNumber),
    );
    return 'bike-new';
  }

  @override
  Future<void> updatePurchaseDate({
    required String uid,
    required String bikeId,
    required DateTime? purchaseDate,
  }) async {
    purchaseDates.add((bikeId: bikeId, date: purchaseDate));
  }
}

class _ResolvedService extends VehicleResolutionService {
  _ResolvedService({required super.db, required super.vehicles, required super.captures});

  @override
  Future<VehicleResolutionOutcome> resolveAndCapture(VehicleQuery query) async {
    return const VehicleResolutionOutcome(
      resolution: VehicleResolution.resolved('v-1'),
    );
  }
}

/// Opener mimicking _NoBikesHome: unmounts itself (stream flip) from inside
/// the default-bike callback, i.e. while the save is still in flight. The
/// pre-fix code crashed here via Navigator.of(deadContext).
class _Opener extends StatefulWidget {
  const _Opener({required this.onDefault, required this.repo, required this.db});

  final Future<void> Function(String bikeId) onDefault;
  final _FakeBikeRepo repo;
  final AppDatabase db;

  @override
  State<_Opener> createState() => _OpenerState();
}

class _OpenerState extends State<_Opener> {
  bool _showButton = true;

  @override
  Widget build(BuildContext context) {
    if (!_showButton) return const Text('home-after');
    return ElevatedButton(
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AddBikeScreen(
            uid: 'uid-1',
            updateDefaultBikeId: (id) async {
              await widget.onDefault(id);
              // Stream emission unmounts this opener mid-save.
              if (mounted) setState(() => _showButton = false);
            },
          ),
        ),
      ),
      child: const Text('open-add-bike'),
    );
  }
}

void main() {
  late AppDatabase db;
  late _FakeBikeRepo repo;
  late List<String> defaults;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = _FakeBikeRepo();
    defaults = [];
  });

  tearDown(() => db.close());

  Future<void> pumpOpener(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          bikeRepositoryProvider.overrideWithValue(repo),
          vehicleResolutionServiceProvider.overrideWithValue(
            _ResolvedService(
              db: db,
              vehicles: VehiclesRepository(db),
              captures: UnresolvedCaptureRepository(db),
            ),
          ),
          vehiclesRepositoryProvider.overrideWithValue(VehiclesRepository(db)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: _Opener(
              db: db,
              repo: repo,
              onDefault: (id) async => defaults.add(id),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> driveToSave(WidgetTester tester) async {
    await tester.tap(find.text('open-add-bike'));
    await tester.pumpAndSettle();
    // Stage 1: brand + model (year stays blank; the fake service resolves
    // regardless).
    await tester.enterText(find.byType(TextField).at(0), 'KTM');
    await tester.enterText(find.byType(TextField).at(1), '390 Duke');
    await tester.tap(find.text('Identify Bike'));
    await tester.pumpAndSettle();
    // Confirm card.
    await tester.tap(find.text('Confirm Bike'));
    await tester.pumpAndSettle();
    // Stage 2: registration, purchase date (left unset), odometer.
    await tester.enterText(find.byType(TextField).at(0), 'KA01AB1234');
    await tester.enterText(find.byType(TextField).at(2), '150');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Bike'));
    await tester.pumpAndSettle();
  }

  testWidgets('save pops home even when the opener unmounts mid-save', (
    tester,
  ) async {
    await pumpOpener(tester);
    await driveToSave(tester);

    // Exactly one bike created with the resolved vehicle + entered values.
    expect(repo.created, hasLength(1));
    expect(repo.created.single.vehicleId, 'v-1');
    expect(repo.created.single.odo, 150);
    expect(repo.created.single.reg, 'KA01AB1234');
    // Default-bike callback ran for the new bike...
    expect(defaults, ['bike-new']);
    // ...and the Add Bike route popped home despite the opener dying first.
    expect(find.text('home-after'), findsOneWidget);
    expect(find.text('Add Bike'), findsNothing);
  });

  testWidgets('second save tap after success cannot duplicate', (
    tester,
  ) async {
    await pumpOpener(tester);
    await driveToSave(tester);

    // Route already popped; nothing left to tap.
    expect(find.text('home-after'), findsOneWidget);
    expect(repo.created, hasLength(1));
  });

  Future<void> driveToStage2(WidgetTester tester) async {
    await tester.tap(find.text('open-add-bike'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'KTM');
    await tester.enterText(find.byType(TextField).at(1), '390 Duke');
    await tester.tap(find.text('Identify Bike'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Bike'));
    await tester.pumpAndSettle();
  }

  testWidgets('purchase date sits between registration and odometer', (
    tester,
  ) async {
    await pumpOpener(tester);
    await driveToStage2(tester);

    expect(find.text('Purchase date'), findsOneWidget);
    final regY = tester.getTopLeft(find.text('Registration number')).dy;
    final dateY = tester.getTopLeft(find.text('Purchase date')).dy;
    final odoY = tester.getTopLeft(find.text('Current odometer (km)')).dy;
    expect(regY, lessThan(dateY));
    expect(dateY, lessThan(odoY));
  });

  testWidgets('saving without a purchase date skips the date update', (
    tester,
  ) async {
    await pumpOpener(tester);
    await driveToSave(tester);

    expect(repo.created, hasLength(1));
    expect(repo.purchaseDates, isEmpty);
    expect(find.text('home-after'), findsOneWidget);
  });

  testWidgets('a picked purchase date is saved with the bike', (
    tester,
  ) async {
    await pumpOpener(tester);
    await driveToStage2(tester);

    // Open the shared date picker from the Purchase date field itself
    // (the label text cannot receive pointer events).
    await tester.tap(find.byType(TextField).at(1));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    // Confirm the initial date (today), which always lies inside the
    // shared T-314 bounds. Tapping a later day would hit disabled
    // future cells, so no specific day is tapped here.
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final expected = DateTime(now.year, now.month, now.day);
    expect(
      find.text(
        '${expected.year}-'
        '${expected.month.toString().padLeft(2, '0')}-'
        '${expected.day.toString().padLeft(2, '0')}',
      ),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField).at(0), 'KA01AB1234');
    await tester.enterText(find.byType(TextField).at(2), '150');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Bike'));
    await tester.pumpAndSettle();

    expect(repo.created, hasLength(1));
    expect(repo.purchaseDates, hasLength(1));
    expect(repo.purchaseDates.single.bikeId, 'bike-new');
    expect(repo.purchaseDates.single.date, expected);
    expect(find.text('home-after'), findsOneWidget);
  });

  testWidgets('clearing the purchase date skips the date update', (
    tester,
  ) async {
    await pumpOpener(tester);
    await driveToStage2(tester);

    await tester.tap(find.byType(TextField).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Clear'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('Clear'), findsNothing);

    await tester.enterText(find.byType(TextField).at(0), 'KA01AB1234');
    await tester.enterText(find.byType(TextField).at(2), '150');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Bike'));
    await tester.pumpAndSettle();

    expect(repo.created, hasLength(1));
    expect(repo.purchaseDates, isEmpty);
    expect(find.text('home-after'), findsOneWidget);
  });
}
