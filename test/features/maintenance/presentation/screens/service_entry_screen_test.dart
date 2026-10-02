// T-305 — ServiceEntryScreen widget tests.
//
// Real in-memory Drift database + real ServiceRecordRepository to observe
// persistence; the bike stream and schedule rule are scripted through
// provider overrides (bike context arrives as plain constructor values).

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/bikes/bike_repository.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/maintenance/data/service_interval_rules_repository.dart';
import 'package:mainstnd/features/maintenance/data/service_record_repository.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_record.dart';
import 'package:mainstnd/features/maintenance/presentation/providers/maintenance_providers.dart';
import 'package:mainstnd/features/maintenance/presentation/screens/service_entry_screen.dart';

const _uid = 'uid-1';
const _bikeId = 'bike-1';
const _vehicleId = 'ktm_390_duke_399';

const _bike = Bike(
  bikeId: _bikeId,
  vehicleId: _vehicleId,
  currentOdometer: 5000,
);

Future<void> _seedRule(AppDatabase db) {
  return db
      .into(db.serviceIntervalRules)
      .insert(
        ServiceIntervalRulesCompanion.insert(
          vehicleId: _vehicleId,
          costTier: 'premium',
          serviceSchedule: const <dynamic>[
            <String, dynamic>{
              'serviceNumber': 1,
              'serviceLabel': '1st Free Service',
              'intervalKm': 500,
              'intervalDays': 30,
              'maintenanceItems': <dynamic>[
                <String, dynamic>{
                  'item': 'Engine oil',
                  'action': 'replace',
                  'itemType': 'engineOil',
                  'priority': 'required',
                },
              ],
            },
          ],
          source: const <String, dynamic>{
            'sourceUrl': 'https://www.ktm.com/en-in',
          },
          lastVerified: '2026-08-17',
        ),
      );
}

void main() {
  late AppDatabase db;
  late ServiceRecordRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = ServiceRecordRepository(db);
  });

  tearDown(() => db.close());

  Future<void> pumpScreen(WidgetTester tester) async {
    // The form is taller than the default 600px test viewport: enlarge
    // it so every field and button is hittable without scrolling.
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serviceRecordRepositoryProvider.overrideWithValue(repo),
          // Route every repository seam to the test database: the real
          // appDatabaseProvider would open the platform documents
          // directory (no plugin under flutter test) and leave timers
          // that fail post-test teardown checks.
          serviceIntervalRulesRepositoryProvider.overrideWithValue(
            ServiceIntervalRulesRepository(db),
          ),
          bikeStreamProvider(
            (uid: _uid, bikeId: _bikeId),
          ).overrideWith((ref) => Stream.value(_bike)),
        ],
        child: MaterialApp(
          // Same tester quirk documented in fill_up_entry_screen_test:
          // NoSplash avoids shader-backed ink splash paints that throw
          // in flutter_tester.
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: const ServiceEntryScreen(uid: _uid, bikeId: _bikeId),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> enterService(
    WidgetTester tester, {
    String type = 'Oil change',
    String odo = '5100',
  }) async {
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), type);
    await tester.enterText(fields.at(1), odo);
  }

  /// Taps Save and settles across zones: the save writes through drift,
  /// which only completes in the real async zone (see the note in
  /// session_recovery_test.dart), while animations settle in fake time.
  /// No pumpAndSettle at the end: on success the screen keeps its busy
  /// spinner (the production pushed route pops away; the test home route
  /// cannot), so settle with bounded pumps instead.
  Future<void> tapSave(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save service'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pump();
  }

  testWidgets('renders the service form', (tester) async {
    await pumpScreen(tester);

    expect(find.text('Log service'), findsWidgets);
    expect(find.text('What was serviced'), findsOneWidget);
    expect(find.text('Odometer (km)'), findsOneWidget);
    expect(find.text('Save service'), findsOneWidget);
  });

  testWidgets('empty service type blocks submission', (tester) async {
    await pumpScreen(tester);

    await enterService(tester, type: '');
    await tapSave(tester);

    expect(find.text('Describe what was serviced.'), findsOneWidget);
    expect(await db.select(db.serviceRecords).get(), isEmpty);
  });

  testWidgets('valid save persists locally and queues', (tester) async {
    await pumpScreen(tester);

    await enterService(tester);
    await tapSave(tester);

    final rows = await db.select(db.serviceRecords).get();
    expect(rows, hasLength(1));
    expect(rows.single.serviceType, 'Oil change');
    expect(rows.single.odometerKm, 5100);
    expect(rows.single.pendingSync, isTrue);
    expect(find.text('Service saved — it will sync when back online.'),
        findsOneWidget);
  });

  testWidgets('decreasing odometer names the previous reading',
      (tester) async {
    await tester.runAsync(() => repo.create(
      record: ServiceRecord(
        id: 'prev-1',
        serviceType: 'Oil change',
        odometerKm: 5000,
        serviceDate: DateTime(2026, 9, 20, 10),
      ),
      bikeId: _bikeId,
      ownerUid: _uid,
    ));
    await pumpScreen(tester);

    await enterService(tester, odo: '4900');
    await tapSave(tester);

    expect(find.textContaining('5000 km'), findsOneWidget);
    expect(await db.select(db.serviceRecords).get(), hasLength(1));
  });

  testWidgets('schedule items are offered and saved as identifiers',
      (tester) async {
    await tester.runAsync(() => _seedRule(db));
    await pumpScreen(tester);

    // The reference item renders with its label; checking it stores
    // the stable itemType identifier.
    expect(find.text('Engine oil'), findsOneWidget);
    await tester.tap(find.text('Engine oil'));
    await tester.pumpAndSettle();

    await enterService(tester);
    await tapSave(tester);

    final rows = await db.select(db.serviceRecords).get();
    expect(rows, hasLength(1));
    expect(List<String>.from(rows.single.maintenanceItems), ['engineOil']);
  });
}
