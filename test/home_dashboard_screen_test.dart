// Dashboard carousel/selector/history navigation tests.
//
// The dashboard keeps every functional contract through its visual reskin:
// bike selection via the "View all bikes" sheet (sold excluded), detail
// with both Phase-4 seams via carousel page tap, per-bike fill-up history
// via the fuel stat, purchase-date reconciliation surface intact.
//
// Fixed-frame settling: the background wheels rotate infinitely, so
// pumpAndSettle would time out by design (same pattern as the auth tests).

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/bikes/bike_repository.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/fuel/data/fill_up_repository.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';
import 'package:mainstnd/features/maintenance/domain/models/vehicle_document.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_record.dart';
import 'package:mainstnd/features/maintenance/domain/reminder_calculator.dart';
import 'package:mainstnd/features/maintenance/domain/warranty_status.dart';
import 'package:mainstnd/features/maintenance/presentation/providers/maintenance_providers.dart';
import 'package:mainstnd/features/maintenance/presentation/screens/bike_detail_screen.dart';
import 'package:mainstnd/features/rides/data/ride_repository.dart';
import 'package:mainstnd/features/rides/presentation/providers/ride_providers.dart';
import 'package:mainstnd/features/rides/presentation/screens/rides_history_screen.dart';
import 'package:mainstnd/home_dashboard_screen.dart';

Bike _bike(String id, [BikeStatus status = BikeStatus.active]) => Bike(
      bikeId: id,
      vehicleId: 'vehicle-$id',
      currentOdometer: 1000,
      registrationNumber: 'REG-$id',
      status: status,
    );

/// Fixed-frame settle instead of pumpAndSettle (infinite wheel animation).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Pumps the dashboard with a captured default-bike writer. Providers that
/// reach Drift/the network are stubbed: deterministic display names, an
/// in-memory database for fuel reads, and an empty next-service state.
Future<void> _pumpDashboard(
  WidgetTester tester, {
  required List<Bike> bikes,
  required String? defaultBikeId,
  required Future<void> Function(String bikeId) onSelect,
  required AppDatabase db,
  Future<void> Function()? onPurchaseDateSaved,
  Widget Function(String bikeId)? ridesTabBuilder,
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [
        vehicleDisplayNameProvider.overrideWith((ref, arg) => 'Name-$arg'),
        appDatabaseProvider.overrideWithValue(db),
        nextServiceReminderProvider.overrideWith(
          (ref, arg) => const ServiceKnown(null),
        ),
        // Detail pushes from the dashboard inherit these: the active bike
        // with empty history, so navigation lands on real content.
        bikeStreamProvider.overrideWith(
          (ref, key) => Stream.value(
            bikes.firstWhere((b) => b.bikeId == key.bikeId),
          ),
        ),
        serviceRecordsStreamProvider.overrideWith(
          (ref, key) => Stream.value(const <ServiceRecord>[]),
        ),
        documentsStreamProvider.overrideWith(
          (ref, key) => Stream.value(const <VehicleDocument>[]),
        ),
        warrantyStatusProvider.overrideWith(
          (ref, key) => const WarrantyInfo(
            status: WarrantyStatus(
              coverage: WarrantyCoverage.unknown,
              missedServiceRisk: false,
            ),
          ),
        ),
        rideRepositoryProvider.overrideWithValue(RideRepository(db)),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: HomeDashboardScreen(
            uid: 'uid-1',
            bikes: bikes,
            defaultBikeId: defaultBikeId,
            updateDefaultBikeId: onSelect,
            signingOut: false,
            signOutRefusal: null,
            onSignOut: () {},
            onPurchaseDateSaved: onPurchaseDateSaved,
            ridesTabBuilder: ridesTabBuilder ??
                (bikeId) => RidesHistoryScreen(
                      bikeId: bikeId,
                      uid: 'uid-1',
                    ),
          ),
        ),
      ),
    ),
  );
}

/// Seeds two bikes with distinct fill-up records: A × 2, B × 1.
///
/// Dated September 2026 on purpose: these seeds sit OUTSIDE the current
/// calendar month, so the dashboard's month card starts at zero (see the
/// "saved fill-up refreshes the mounted dashboard" test). Use
/// [_seedCurrentMonthFillUps] when the history screen's rows matter — it
/// shows the current month only.
Future<void> _seedFillUps(AppDatabase db) async {
  final repo = FillUpRepository(db);
  Future<void> add(String id, String bike, DateTime at, int odo) =>
      repo.create(
        fillUp: FillUp(
          id: id,
          timestamp: at,
          litres: 10.0,
          odometerKm: odo,
          isFullTank: true,
        ),
        bikeId: bike,
        ownerUid: 'uid-1',
      );
  await add('fa-1', 'A', DateTime(2026, 9, 1), 10000);
  await add('fa-2', 'A', DateTime(2026, 9, 2), 10500);
  await add('fb-1', 'B', DateTime(2026, 9, 3), 40000);
}

/// The same two bikes (A × 2, B × 1), dated inside the current calendar
/// month: the Fill-up History screen shows that month only, so its rows
/// need current-month records to exist.
Future<void> _seedCurrentMonthFillUps(AppDatabase db) async {
  final repo = FillUpRepository(db);
  final now = DateTime.now();
  Future<void> add(String id, String bike, DateTime at, int odo) =>
      repo.create(
        fillUp: FillUp(
          id: id,
          timestamp: at,
          litres: 10.0,
          odometerKm: odo,
          isFullTank: true,
        ),
        bikeId: bike,
        ownerUid: 'uid-1',
      );
  await add('fa-1', 'A', DateTime(now.year, now.month, 1), 10000);
  await add('fa-2', 'A', DateTime(now.year, now.month, 2), 10500);
  await add('fb-1', 'B', DateTime(now.year, now.month, 3), 40000);
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  testWidgets('view-all opens the My Bikes selector', (tester) async {
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), _bike('B')],
      defaultBikeId: 'B',
      onSelect: (_) async {},
      db: db,
    );
    await _settle(tester);

    // Carousel shows the default bike with its ACTIVE badge...
    expect(find.text('ACTIVE BIKE'), findsOneWidget);

    // ...and "View all bikes" opens the selector listing the bikes.
    await tester.tap(find.text('View all bikes'));
    await _settle(tester);
    expect(find.text('My Bikes'), findsWidgets);
    expect(find.text('Name-vehicle-A - REG-A'), findsOneWidget);
    expect(find.text('Name-vehicle-B - REG-B'), findsWidgets);
  });

  testWidgets('dashboard has no standalone My Bikes section', (tester) async {
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), _bike('B')],
      defaultBikeId: 'B',
      onSelect: (_) async {},
      db: db,
    );
    await _settle(tester);

    // No section title anywhere: selection lives only in the sheet.
    expect(find.textContaining('My Bikes ('), findsNothing);
  });

  testWidgets('Current Bike selector excludes sold bikes', (tester) async {
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), _bike('S', BikeStatus.sold)],
      defaultBikeId: 'A',
      onSelect: (_) async {},
      db: db,
    );
    await _settle(tester);

    await tester.tap(find.text('View all bikes'));
    await _settle(tester);

    // Eligible bike listed; sold bike absent from selection.
    expect(find.text('Name-vehicle-A - REG-A'), findsWidgets);
    expect(find.textContaining('REG-S'), findsNothing);
  });

  testWidgets('selecting a row persists it as default (A)', (tester) async {
    final selected = <String>[];
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), _bike('B')],
      defaultBikeId: 'B',
      onSelect: (id) async => selected.add(id),
      db: db,
    );
    await _settle(tester);

    await tester.tap(find.text('View all bikes'));
    await _settle(tester);
    await tester.tap(find.text('Name-vehicle-A - REG-A'));
    await _settle(tester);

    expect(selected, ['A']);
    // Returned to the dashboard: the selector sheet is gone.
    expect(find.text('Name-vehicle-A - REG-A'), findsNothing);
  });

  testWidgets('selection changes default A -> B with no duplication', (
    tester,
  ) async {
    final selected = <String>[];
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), _bike('B')],
      defaultBikeId: 'A',
      onSelect: (id) async => selected.add(id),
      db: db,
    );
    await _settle(tester);

    await tester.tap(find.text('View all bikes'));
    await _settle(tester);
    await tester.tap(find.text('Name-vehicle-B - REG-B'));
    await _settle(tester);

    // Exactly one persistence call, for B only: no bike created,
    // duplicated, or deleted by selection.
    expect(selected, ['B']);
  });

  testWidgets('swiping the carousel browses bikes without errors', (
    tester,
  ) async {
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), _bike('B')],
      defaultBikeId: 'A',
      onSelect: (_) async {},
      db: db,
    );
    await _settle(tester);

    // Starts on the active bike.
    expect(find.text('Name-vehicle-A'), findsWidgets);
    expect(find.text('Name-vehicle-B'), findsNothing);

    // Vertical swipe moves to the next bike; the drums follow the
    // displayed page and nothing throws mid-animation.
    await tester.fling(find.byType(PageView), const Offset(0, -500), 3000);
    await _settle(tester);

    expect(find.text('Name-vehicle-B'), findsWidgets);
    expect(find.text('Name-vehicle-A'), findsNothing);
  });

  testWidgets('dashboard resolves the newly selected bike', (tester) async {
    // Rebuilt with defaultBikeId B (as the parent does after the stream
    // emits the persisted default): the carousel shows B as ACTIVE.
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), _bike('B')],
      defaultBikeId: 'B',
      onSelect: (_) async {},
      db: db,
    );
    await _settle(tester);

    expect(find.text('ACTIVE BIKE'), findsOneWidget);
    expect(find.text('Name-vehicle-B'), findsWidgets);
  });

  testWidgets('carousel page opens Bike Details with fuel seam', (
    tester,
  ) async {
    final bikeB = _bike('B');
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), bikeB],
      defaultBikeId: 'B',
      onSelect: (_) async {},
      db: db,
      onPurchaseDateSaved: () async {},
    );
    await _settle(tester);

    // Tapping the carousel page opens details for the displayed bike.
    await tester.tap(find.text('Name-vehicle-B'));
    await _settle(tester);

    // Purchase-date management (T-315 seam surface) is intact.
    expect(find.textContaining('Purchased:'), findsOneWidget);

    // The Rides tab renders the history screen (no recording controls).
    await tester.tap(find.text('Rides').first);
    await _settle(tester);
    expect(find.text('No Recorded Ride Yet'), findsOneWidget);
  });

  testWidgets('summary card shows fuel and mileage metrics', (tester) async {
    await tester.runAsync(() => _seedFillUps(db));
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), _bike('B')],
      defaultBikeId: 'A',
      onSelect: (_) async {},
      db: db,
    );
    await _settle(tester);

    final averageX = tester.getCenter(find.text('AVERAGE MILEAGE')).dx;
    final fuelX = tester.getCenter(find.text('TOTAL FUEL ADDED')).dx;
    expect(fuelX, lessThan(averageX));
    // No clipping: every label fully laid out.
    expect(tester.takeException(), isNull);
  });

  testWidgets('fuel summary opens history for the displayed bike only', (
    tester,
  ) async {
    // Current-month records: the history screen shows that month only.
    await tester.runAsync(() => _seedCurrentMonthFillUps(db));
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), _bike('B')],
      defaultBikeId: 'A',
      onSelect: (_) async {},
      db: db,
    );
    await _settle(tester);

    // Tapping the summary card opens history, filtered to the displayed
    // bike (A): same navigation contract the old fuel stat owned.
    await tester.tap(find.text('TOTAL FUEL ADDED'));
    await _settle(tester);

    expect(find.text('Fill-up History'), findsOneWidget);
    expect(find.textContaining('10000 km'), findsOneWidget);
    expect(find.textContaining('10500 km'), findsOneWidget);
    expect(find.textContaining('40000 km'), findsNothing);
  });

  testWidgets('switching default changes the history target', (tester) async {
    // Current-month records: the history screen shows that month only.
    await tester.runAsync(() => _seedCurrentMonthFillUps(db));
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), _bike('B')],
      defaultBikeId: 'B',
      onSelect: (_) async {},
      db: db,
    );
    await _settle(tester);

    // Summary opens history for B: no stale A records.
    await tester.tap(find.text('TOTAL FUEL ADDED'));
    await _settle(tester);

    expect(find.textContaining('40000 km'), findsOneWidget);
    expect(find.textContaining('10000 km'), findsNothing);
  });

  testWidgets('back from history returns to the same dashboard', (
    tester,
  ) async {
    await tester.runAsync(() => _seedFillUps(db));
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), _bike('B')],
      defaultBikeId: 'A',
      onSelect: (_) async {},
      db: db,
    );
    await _settle(tester);

    await tester.tap(find.text('TOTAL FUEL ADDED'));
    await _settle(tester);
    expect(find.text('Fill-up History'), findsOneWidget);

    await tester.pageBack();
    await _settle(tester);
    expect(find.text('ACTIVE BIKE'), findsOneWidget);
  });

  testWidgets('summary card shows fuel and mileage metrics', (tester) async {
    await tester.runAsync(() => _seedFillUps(db));
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), _bike('B')],
      defaultBikeId: 'A',
      onSelect: (_) async {},
      db: db,
    );
    await _settle(tester);

    // Merged card: fuel metrics left, mileage metric right, all visible.
    expect(find.text('TOTAL FUEL ADDED'), findsOneWidget);
    expect(find.text('TOTAL COST'), findsOneWidget);
    expect(find.text('AVERAGE MILEAGE'), findsOneWidget);
    expect(
      tester.getCenter(find.text('TOTAL FUEL ADDED')).dx,
      lessThan(tester.getCenter(find.text('AVERAGE MILEAGE')).dx),
    );
    expect(find.text('50.0 km/l'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved fill-up refreshes the mounted dashboard', (tester) async {
    final fab = find.byWidgetPredicate(
      (w) => w is Icon && w.icon == Icons.add && w.size == 30,
    );
    await tester.runAsync(() => _seedFillUps(db));
    await _pumpDashboard(
      tester,
      bikes: [_bike('A'), _bike('B')],
      defaultBikeId: 'A',
      onSelect: (_) async {},
      db: db,
    );
    await _settle(tester);
    // September seeds are outside the current month: the summary starts
    // at zero for this month.
    expect(find.text('0.00 L'), findsOneWidget);

    // Menu → Fill-up → entry screen (same pumpWidget, no remount).
    await tester.tap(fab);
    await _settle(tester);
    await tester.tap(find.text('Fill-up'));
    await _settle(tester);
    expect(find.text('New fill-up'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('odometerField')), '11000');
    await tester.enterText(find.byKey(const Key('litresField')), '9.5');
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Save fill-up'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _settle(tester);
    await tester.tap(find.text('Save fill-up'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    // Wall-clock wait: the Drift write round-trips a background isolate
    // outside fake-async test time (same pattern as the entry-screen
    // save tests).
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      if (find.text('New fill-up').evaluate().isEmpty) break;
    }
    await _settle(tester);
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      if (find.text('9.50 L').evaluate().isNotEmpty) break;
    }

    // Returned to the dashboard and the month summary reflects the new
    // fill-up without restart.
    expect(find.text('New fill-up'), findsNothing);
    expect(find.text('9.50 L'), findsOneWidget);
  });

  testWidgets('BikeDetailScreen shows history screen and purchase seam', (
    tester,
  ) async {
    var purchaseSaved = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vehicleDisplayNameProvider.overrideWith((ref, arg) => 'Name-$arg'),
          appDatabaseProvider.overrideWithValue(db),
          bikeStreamProvider.overrideWith((ref, arg) => Stream.value(_bike('B'))),
          serviceRecordsStreamProvider.overrideWith(
            (ref, arg) => Stream.value(const <ServiceRecord>[]),
          ),
          documentsStreamProvider.overrideWith(
            (ref, arg) => Stream.value(const <VehicleDocument>[]),
          ),
          nextServiceReminderProvider.overrideWith(
            (ref, arg) => const ServiceKnown(null),
          ),
          warrantyStatusProvider.overrideWith(
            (ref, key) => const WarrantyInfo(
              status: WarrantyStatus(
                coverage: WarrantyCoverage.unknown,
                missedServiceRisk: false,
              ),
            ),
          ),
          rideRepositoryProvider.overrideWithValue(RideRepository(db)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: BikeDetailScreen(
              uid: 'uid-1',
              bikeId: 'B',
              bikeName: 'Name-vehicle-B',
              onPurchaseDateSaved: () async => purchaseSaved = true,
              ridesTabBuilder: (bikeId) => RidesHistoryScreen(
                bikeId: bikeId,
                uid: 'uid-1',
              ),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);

    // Purchase-date management (T-315 seam surface) is intact.
    expect(find.textContaining('Purchased:'), findsOneWidget);

    await tester.tap(find.text('Rides').first);
    await _settle(tester);
    expect(find.text('No Recorded Ride Yet'), findsOneWidget);
    expect(purchaseSaved, isFalse);
  });

  group('action overlay', () {
    Future<void> pumpMenu(WidgetTester tester) async {
      await _pumpDashboard(
        tester,
        bikes: [_bike('A'), _bike('B')],
        defaultBikeId: 'A',
        onSelect: (_) async {},
        db: db,
      );
      await _settle(tester);
    }

    final fabAdd = find.byWidgetPredicate(
      (w) => w is Icon && w.icon == Icons.add && w.size == 30,
    );

    testWidgets('closed state shows a single +', (tester) async {
      await pumpMenu(tester);

      expect(fabAdd, findsOneWidget);
      expect(find.text('Fill-up'), findsNothing);
      expect(find.byIcon(Icons.close), findsNothing);
    });

    testWidgets('tap + opens overlay with both actions', (tester) async {
      await pumpMenu(tester);

      await tester.tap(fabAdd);
      await _settle(tester);

      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.text('Fill-up'), findsOneWidget);
      expect(find.text('Add Bike'), findsOneWidget);
    });

    testWidgets('tap x closes the overlay', (tester) async {
      await pumpMenu(tester);

      await tester.tap(fabAdd);
      await _settle(tester);
      await tester.tap(find.byIcon(Icons.close));
      await _settle(tester);

      expect(fabAdd, findsOneWidget);
      expect(find.text('Fill-up'), findsNothing);
    });

    testWidgets('Fill-up action uses the existing entry flow', (
      tester,
    ) async {
      await pumpMenu(tester);

      await tester.tap(fabAdd);
      await _settle(tester);
      await tester.tap(find.text('Fill-up'));
      await _settle(tester);

      expect(find.text('New fill-up'), findsOneWidget);
    });

    testWidgets('Add Bike action uses the existing add flow', (tester) async {
      await pumpMenu(tester);

      await tester.tap(fabAdd);
      await _settle(tester);
      await tester.tap(find.text('Add Bike'));
      await _settle(tester);

      // AddBikeScreen builds with its title; navigation completed.
      expect(find.text('Add Bike'), findsWidgets);
    });
  });
}
