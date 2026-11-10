// T-314 — estimated badge and purchase-date row widget tests.
//
// BikeDetailScreen pumped with scripted bike/status streams: badge and
// purchase-row rendering are pure UI over the T-307 provider contract,
// so the status provider is overridden directly while the bike stream
// and (for tap tests) the bike repository are faked. No Firestore, no
// network.
//
// The tab strip is covered too: the Service and Warranty tabs are one
// "Service & Warranty" tab, and every other tab must still open its own
// content.

// ignore_for_file: subtype_of_sealed_class

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/bikes/bike_repository.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/core/theme/app_theme.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_interval_rule.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_record.dart';
import 'package:mainstnd/features/maintenance/domain/models/vehicle_document.dart';
import 'package:mainstnd/features/maintenance/domain/models/warranty_rule.dart';
import 'package:mainstnd/features/maintenance/domain/reminder_calculator.dart';
import 'package:mainstnd/features/maintenance/domain/warranty_status.dart';
import 'package:mainstnd/features/maintenance/presentation/providers/maintenance_providers.dart';
import 'package:mainstnd/features/maintenance/presentation/screens/bike_detail_screen.dart';
import 'package:mainstnd/features/rides/data/ride_repository.dart';
import 'package:mainstnd/features/rides/presentation/providers/ride_providers.dart';

const _uid = 'uid-1';
const _bikeId = 'bike-1';

Bike _bike({DateTime? purchaseDate}) => Bike(
  bikeId: _bikeId,
  vehicleId: 'test_vehicle',
  currentOdometer: 2000,
  purchaseDate: purchaseDate,
);

ServiceReminder _reminder({
  required bool fromHistory,
  String? serviceType,
}) => ServiceReminder(
  scheduleEntry: ServiceScheduleEntry(
    serviceNumber: 1,
    serviceLabel: '1st Service',
    intervalKm: 5000,
    intervalDays: 180,
    maintenanceItems: [],
    serviceType: serviceType,
  ),
  urgency: ReminderUrgency.upToDate,
  triggerReason: TriggerReason.none,
  anchor: StatusAnchor(
    date: DateTime(2026, 1, 1),
    odometerKm: 0,
    fromHistory: fromHistory,
  ),
  kmRemaining: 3000,
  daysRemaining: 150,
);

class _BikeDoc extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  final List<Map<String, dynamic>> updates = [];

  @override
  Future<void> update(Map<Object, Object?> data) async {
    updates.add(Map<String, dynamic>.from(data));
  }
}

class _BikesCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _BikesCollection(this.bikeDoc);

  final _BikeDoc bikeDoc;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) => bikeDoc;
}

class _UserDoc extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  _UserDoc(this.bikes);

  final _BikesCollection bikes;

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) => bikes;
}

class _UsersCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _UsersCollection(this.userDoc);

  final _UserDoc userDoc;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) => userDoc;
}

class _FakeFirestore extends Fake implements FirebaseFirestore {
  _FakeFirestore(this.users);

  final _UsersCollection users;

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) => users;
}

void main() {
  late _BikeDoc bikeDoc;

  setUp(() {
    bikeDoc = _BikeDoc();
  });

  Future<void> pumpDetail(
    WidgetTester tester, {
    Bike? bike,
    ServiceStatus status = const ServiceKnown(null),
    WarrantyInfo warranty = const WarrantyInfo(
      status: WarrantyStatus(
        coverage: WarrantyCoverage.unknown,
        missedServiceRisk: false,
      ),
    ),
    List<ServiceRecord> records = const [],
    ServiceIntervalRule? costRule,
    Widget Function(String bikeId)? ridesTabBuilder,
    Widget Function(String bikeId)? fuelTabBuilder,
  }) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(() => db.close());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          bikeStreamProvider(
            (uid: _uid, bikeId: _bikeId),
          ).overrideWith(
            (ref) => Stream.value(
              bike ??
                  _bike(purchaseDate: DateTime(2026, 1, 1)),
            ),
          ),
          nextServiceReminderProvider(
            (uid: _uid, bikeId: _bikeId),
          ).overrideWith((ref) async => status),
          serviceRecordsStreamProvider(
            (uid: _uid, bikeId: _bikeId),
          ).overrideWith((ref) => Stream.value(records)),
          documentsStreamProvider(
            (uid: _uid, bikeId: _bikeId),
          ).overrideWith((ref) => Stream.value(const <VehicleDocument>[])),
          warrantyStatusProvider(
            (uid: _uid, bikeId: _bikeId),
          ).overrideWith((ref) async => warranty),
          serviceIntervalRuleProvider(
            'test_vehicle',
          ).overrideWith((ref) async {
            final rule = costRule;
            if (rule == null) throw StateError('no rule');
            return rule;
          }),
          bikeRepositoryProvider.overrideWithValue(
            BikeRepository(
              firestore: _FakeFirestore(
                _UsersCollection(_UserDoc(_BikesCollection(bikeDoc))),
              ),
            ),
          ),
          rideRepositoryProvider.overrideWithValue(RideRepository(db)),
        ],
        child: MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: BikeDetailScreen(
            uid: _uid,
            bikeId: _bikeId,
            bikeName: 'Test Bike',
            ridesTabBuilder: ridesTabBuilder,
            fuelTabBuilder: fuelTabBuilder,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('estimated badge shows for purchase-anchored reminder',
      (tester) async {
    await pumpDetail(
      tester,
      status: ServiceKnown(_reminder(fromHistory: false)),
    );

    expect(find.textContaining('Estimated schedule'), findsOneWidget);
    expect(find.text('1st Service'), findsOneWidget);
    expect(find.text('Service status unknown'), findsNothing);
  });

  testWidgets('history-backed reminder shows no estimated copy',
      (tester) async {
    await pumpDetail(
      tester,
      status: ServiceKnown(_reminder(fromHistory: true)),
    );

    expect(find.textContaining('Estimated schedule'), findsNothing);
    expect(find.text('1st Service'), findsOneWidget);
  });

  testWidgets('null reminder keeps existing copy without badge',
      (tester) async {
    await pumpDetail(tester);

    expect(find.textContaining('No upcoming service found'), findsOneWidget);
    expect(find.textContaining('Estimated schedule'), findsNothing);
  });

  testWidgets('unknown keeps existing copy without badge', (tester) async {
    await pumpDetail(tester, status: const ServiceUnknown());

    expect(find.textContaining('Service status unknown'), findsOneWidget);
    expect(find.textContaining('Estimated schedule'), findsNothing);
  });

  testWidgets('configured free service is shown as Free', (tester) async {
    await pumpDetail(
      tester,
      status: ServiceKnown(_reminder(fromHistory: false, serviceType: 'free')),
    );

    expect(find.text('Free'), findsOneWidget);
    expect(find.text('Paid'), findsNothing);
    expect(find.text('Not classified'), findsNothing);
  });

  testWidgets('configured paid service is shown as Paid', (tester) async {
    await pumpDetail(
      tester,
      status: ServiceKnown(_reminder(fromHistory: false, serviceType: 'paid')),
    );

    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('Free'), findsNothing);
    expect(find.text('Not classified'), findsNothing);
  });

  testWidgets('missing classification is shown as Not classified', (
    tester,
  ) async {
    await pumpDetail(
      tester,
      status: ServiceKnown(_reminder(fromHistory: false)),
    );

    expect(find.text('Not classified'), findsOneWidget);
    expect(find.text('Free'), findsNothing);
    expect(find.text('Paid'), findsNothing);
  });

  testWidgets('purchase row shows the current date', (tester) async {
    await pumpDetail(
      tester,
      bike: _bike(purchaseDate: DateTime(2025, 3, 15)),
    );

    expect(find.textContaining('2025-03-15'), findsOneWidget);
  });

  testWidgets('purchase row shows Not set without a date', (tester) async {
    await pumpDetail(tester, bike: _bike());

    expect(find.textContaining('Not set'), findsOneWidget);
  });

  testWidgets("I don't know stores null", (tester) async {
    await pumpDetail(tester);

    await tester.tap(find.text("I don't know"));
    await tester.pumpAndSettle();

    expect(bikeDoc.updates.single, {'purchaseDate': null});
    expect(find.text('Purchase date saved.'), findsOneWidget);
  });

  testWidgets('change saves the picked date', (tester) async {
    await pumpDetail(tester);

    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(bikeDoc.updates, hasLength(1));
    final saved = bikeDoc.updates.single['purchaseDate'] as DateTime;
    final today = DateTime.now();
    expect(saved.year, today.year);
    expect(saved.month, today.month);
    expect(saved.day, today.day);
  });

  WarrantyInfo makeWarranty(
    WarrantyCoverage coverage, {
    bool missedServiceRisk = false,
    bool withDisclaimer = true,
  }) =>
      WarrantyInfo(
        status: WarrantyStatus(
          coverage: coverage,
          limitingLimit: coverage == WarrantyCoverage.exceededTime
              ? WarrantyLimit.time
              : coverage == WarrantyCoverage.exceededMileage
                  ? WarrantyLimit.mileage
                  : null,
          missedServiceRisk: missedServiceRisk,
        ),
        rule: withDisclaimer
            ? const WarrantyRule(
                brandId: 'ktm',
                brand: 'KTM',
                disclaimerNote: 'Verify with your dealer.',
                source: <String, dynamic>{'sourceTitle': 't'},
                lastVerified: '2026-08-16',
              )
            : null,
      );

  ServiceIntervalRule makeCostRule() => const ServiceIntervalRule(
    vehicleId: 'test_vehicle',
    costTier: 'premium',
    serviceSchedule: [],
    source: <String, dynamic>{'sourceTitle': 't'},
    lastVerified: '2026-08-17',
  );

  ServiceRecord makeCostRecord(double? cost) => ServiceRecord(
    id: 'r-$cost',
    serviceType: 'test',
    odometerKm: 1000,
    serviceDate: DateTime(2026, 1, 1),
    costInr: cost,
  );

  testWidgets('warranty within renders without risk or void language',
      (tester) async {
    await pumpDetail(
      tester,
      warranty: makeWarranty(WarrantyCoverage.within),
    );

    expect(find.text('Within warranty period'), findsOneWidget);
    expect(find.text('Verify with your dealer.'), findsOneWidget);
    expect(find.textContaining('void'), findsNothing);
    expect(find.textContaining('Service timing may affect'), findsNothing);
  });

  testWidgets('warranty exceeded time names the dimension', (tester) async {
    await pumpDetail(
      tester,
      warranty: makeWarranty(WarrantyCoverage.exceededTime),
    );

    expect(find.text('Warranty period exceeded (time)'), findsOneWidget);
  });

  testWidgets('warranty exceeded mileage names the dimension', (tester) async {
    await pumpDetail(
      tester,
      warranty: makeWarranty(WarrantyCoverage.exceededMileage),
    );

    expect(find.text('Warranty mileage exceeded'), findsOneWidget);
  });

  testWidgets('warranty unknown stays distinct', (tester) async {
    await pumpDetail(
      tester,
      warranty: makeWarranty(WarrantyCoverage.unknown, withDisclaimer: false),
    );

    expect(
      find.text('Warranty coverage cannot be determined'),
      findsOneWidget,
    );
    expect(find.text('Within warranty period'), findsNothing);
    expect(find.textContaining('Service timing may affect'), findsNothing);
  });

  testWidgets('missed-service risk renders the risk statement', (tester) async {
    await pumpDetail(
      tester,
      warranty: makeWarranty(
        WarrantyCoverage.within,
        missedServiceRisk: true,
      ),
    );

    expect(
      find.text('Service timing may affect warranty eligibility.'),
      findsOneWidget,
    );
    expect(find.textContaining('void'), findsNothing);
  });

  testWidgets('cost tier displays as a coarse label', (tester) async {
    await pumpDetail(tester, costRule: makeCostRule());

    expect(
      find.textContaining('Reference cost tier'),
      findsOneWidget,
    );
    expect(find.textContaining('premium'), findsOneWidget);
    // No rupee figure is derived from the tier anywhere.
    expect(find.textContaining('₹'), findsNothing);
  });

  testWidgets('missing tier renders unavailable without fabrication',
      (tester) async {
    await pumpDetail(tester);

    expect(find.text('Reference cost tier unavailable.'), findsOneWidget);
    expect(find.textContaining('premium'), findsNothing);
  });

  testWidgets('rider recorded costs display distinctly from tier',
      (tester) async {
    await pumpDetail(
      tester,
      costRule: makeCostRule(),
      records: [makeCostRecord(1200), makeCostRecord(null)],
    );

    expect(find.textContaining('Your recorded costs'), findsOneWidget);
    expect(find.textContaining('₹1200'), findsOneWidget);
  });

  testWidgets('empty cost history renders the empty state', (tester) async {
    await pumpDetail(tester, costRule: makeCostRule());

    expect(find.text('No recorded service costs yet.'), findsOneWidget);
  });

  testWidgets('estimated reminder keeps its label beside warranty',
      (tester) async {
    await pumpDetail(
      tester,
      status: ServiceKnown(_reminder(fromHistory: false)),
      warranty: makeWarranty(WarrantyCoverage.within),
    );

    expect(find.textContaining('Estimated schedule'), findsOneWidget);
    expect(find.text('Within warranty period'), findsOneWidget);
  });

  ServiceReminder reminderWithItems() => ServiceReminder(
    scheduleEntry: const ServiceScheduleEntry(
      serviceNumber: 1,
      serviceLabel: '1st Service',
      intervalKm: 5000,
      intervalDays: 180,
      maintenanceItems: [
        MaintenanceItem(
          item: 'Engine oil',
          action: 'replace',
          priority: 'required',
          itemType: 'engineOil',
        ),
        MaintenanceItem(
          item: 'Brake pads',
          action: 'replace',
          priority: 'required',
          itemType: 'brakePads',
        ),
      ],
    ),
    urgency: ReminderUrgency.upToDate,
    triggerReason: TriggerReason.none,
    anchor: StatusAnchor(
      date: DateTime(2026, 1, 1),
      odometerKm: 0,
      fromHistory: false,
    ),
    kmRemaining: 3000,
    daysRemaining: 150,
  );

  ServiceRecord costRecord(List<String> items, double? cost) => ServiceRecord(
    id: 'r-${items.join(',')}-$cost',
    serviceType: 'test',
    odometerKm: 1000,
    serviceDate: DateTime(2026, 1, 1),
    costInr: cost,
    maintenanceItems: items,
  );

  testWidgets('each upcoming item shows the reference tier', (tester) async {
    await pumpDetail(
      tester,
      status: ServiceKnown(reminderWithItems()),
      costRule: makeCostRule(),
    );

    // Same vehicle tier repeats on both items — legitimate repetition,
    // never a per-item fabrication.
    expect(find.textContaining('Tier: premium'), findsNWidgets(2));
    expect(find.textContaining('Engine oil'), findsOneWidget);
    expect(find.textContaining('Brake pads'), findsOneWidget);
  });

  testWidgets('own costs match by itemType and list individually',
      (tester) async {
    await pumpDetail(
      tester,
      status: ServiceKnown(reminderWithItems()),
      costRule: makeCostRule(),
      records: [
        costRecord(['engineOil'], 1200),
        costRecord(['engineOil'], 1500),
        costRecord(['brakePads'], null),
      ],
    );

    expect(find.text('    Your recorded cost: ₹1200.0'), findsOneWidget);
    expect(find.text('    Your recorded cost: ₹1500.0'), findsOneWidget);
  });

  testWidgets('missing tier renders items without a tier label',
      (tester) async {
    await pumpDetail(
      tester,
      status: ServiceKnown(reminderWithItems()),
    );

    expect(find.textContaining('Tier:'), findsNothing);
    expect(find.textContaining('Engine oil'), findsOneWidget);
  });

  testWidgets('unknown suppresses item tier and cost rendering',
      (tester) async {
    await pumpDetail(
      tester,
      status: const ServiceUnknown(),
      costRule: makeCostRule(),
      records: [costRecord(['engineOil'], 1200)],
    );

    expect(find.textContaining('Tier:'), findsNothing);
    expect(find.text('    Your recorded cost: ₹1200.0'), findsNothing);
    expect(find.textContaining('Service status unknown'), findsOneWidget);
  });

  testWidgets('null reminder suppresses item tier and cost rendering',
      (tester) async {
    await pumpDetail(
      tester,
      costRule: makeCostRule(),
      records: [costRecord(['engineOil'], 1200)],
    );

    expect(find.textContaining('Tier:'), findsNothing);
    expect(find.text('    Your recorded cost: ₹1200.0'), findsNothing);
  });

  testWidgets('estimated and history reminders render items identically',
      (tester) async {
    Future<void> check(bool fromHistory) async {
      final reminder = reminderWithItems();
      await pumpDetail(
        tester,
        status: ServiceKnown(
          ServiceReminder(
            scheduleEntry: reminder.scheduleEntry,
            urgency: reminder.urgency,
            triggerReason: reminder.triggerReason,
            anchor: StatusAnchor(
              date: DateTime(2026, 1, 1),
              odometerKm: 0,
              fromHistory: fromHistory,
            ),
            kmRemaining: reminder.kmRemaining,
            daysRemaining: reminder.daysRemaining,
          ),
        ),
        costRule: makeCostRule(),
        records: [costRecord(['engineOil'], 1200)],
      );
    }

    await check(false);
    expect(find.textContaining('Tier: premium'), findsNWidgets(2));
    expect(find.text('    Your recorded cost: ₹1200.0'), findsOneWidget);

    await check(true);
    expect(find.textContaining('Tier: premium'), findsNWidgets(2));
    expect(find.text('    Your recorded cost: ₹1200.0'), findsOneWidget);
  });

  group('combined Service & Warranty tab', () {
    testWidgets('replaces the separate Service and Warranty tabs', (
      tester,
    ) async {
      await pumpDetail(tester);

      final tabBar = tester.widget<TabBar>(find.byType(TabBar));
      expect(
        tabBar.tabs.map((tab) => (tab as Tab).text),
        ['Service & Warranty', 'Document', 'Rides', 'Fuel'],
      );

      // The old standalone labels are gone from the strip. The
      // "Warranty" heading inside the tab is a section, not a tab.
      expect(
        find.descendant(
          of: find.byType(TabBar),
          matching: find.text('Service'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(TabBar),
          matching: find.text('Warranty'),
        ),
        findsNothing,
      );
    });

    testWidgets('keeps the Service and Warranty sections inside the tab', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        status: ServiceKnown(_reminder(fromHistory: false)),
        warranty: makeWarranty(WarrantyCoverage.within),
      );

      // Service section: log action, schedule, history.
      expect(find.text('Log service'), findsOneWidget);
      expect(find.text('Service'), findsOneWidget);
      expect(find.text('1st Service'), findsOneWidget);
      expect(find.text('Service history'), findsOneWidget);

      // Warranty section: its own heading and its own verdict.
      expect(find.text('Warranty'), findsOneWidget);
      expect(find.text('Within warranty period'), findsOneWidget);
    });

    testWidgets('the remaining tabs still open their own content', (
      tester,
    ) async {
      await pumpDetail(tester);

      await tester.tap(find.text('Document'));
      await tester.pumpAndSettle();
      expect(find.text('Add document'), findsOneWidget);

      await tester.tap(find.text('Rides'));
      await tester.pumpAndSettle();
      expect(find.text('Rides\nComing soon.'), findsOneWidget);

      await tester.tap(find.text('Fuel'));
      await tester.pumpAndSettle();
      expect(find.text('Fuel\nComing soon.'), findsOneWidget);
    });

    testWidgets('the combined label is rendered in full', (tester) async {
      await pumpDetail(tester);

      final label = find.text('Service & Warranty');
      expect(label, findsOneWidget);

      final text = tester.widget<Text>(label);
      expect(text.overflow, isNot(TextOverflow.ellipsis));
      expect(text.maxLines, isNull);

      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: label, matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
    });

    testWidgets('the tab strip still fits the horizontal bar', (
      tester,
    ) async {
      await pumpDetail(tester);

      final tabBar = tester.widget<TabBar>(find.byType(TabBar));
      // MainStnd's tab design: amber indicator, white selected label.
      expect(tabBar.indicatorColor, AppColors.amber);
      expect(tabBar.labelColor, Colors.white);
      expect(tabBar.labelStyle?.fontSize, 14);
      expect(tabBar.labelStyle?.fontWeight, FontWeight.w600);

      // All four labels fit the strip without horizontal scrolling.
      final strip = tester.state<ScrollableState>(
        find
            .descendant(of: find.byType(TabBar), matching: find.byType(Scrollable))
            .first,
      );
      expect(strip.position.maxScrollExtent, 0);
    });
  });

  group('Fuel tab seam', () {
    testWidgets('the Fuel tab shows the injected tab content', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        fuelTabBuilder: (bikeId) => Text('FUEL-CONTENT-$bikeId'),
      );

      await tester.tap(find.text('Fuel'));
      await tester.pumpAndSettle();

      expect(find.text('FUEL-CONTENT-$_bikeId'), findsOneWidget);
    });

    testWidgets('without a builder the Fuel tab keeps its placeholder', (
      tester,
    ) async {
      await pumpDetail(tester);

      await tester.tap(find.text('Fuel'));
      await tester.pumpAndSettle();

      expect(find.text('Fuel\nComing soon.'), findsOneWidget);
    });

    testWidgets('the other tabs are untouched by the Fuel seam', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        fuelTabBuilder: (bikeId) => const Text('FUEL-CONTENT'),
      );

      // Service & Warranty keeps its content.
      expect(find.text('Log service'), findsOneWidget);

      // Document opens its content; Rides shows history screen.
      await tester.tap(find.text('Document'));
      await tester.pumpAndSettle();
      expect(find.text('Add document'), findsOneWidget);

      await tester.tap(find.text('Rides'));
      await tester.pumpAndSettle();
      expect(find.text('Rides\nComing soon.'), findsOneWidget);
    });
  });

  group('Rides tab seam', () {
    testWidgets('the Rides tab shows the injected tab content', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        ridesTabBuilder: (bikeId) => Text('RIDES-CONTENT-$bikeId'),
      );

      await tester.tap(find.text('Rides'));
      await tester.pumpAndSettle();

      expect(find.text('RIDES-CONTENT-$_bikeId'), findsOneWidget);
    });

    testWidgets('without a builder the Rides tab keeps its placeholder', (
      tester,
    ) async {
      await pumpDetail(tester);

      await tester.tap(find.text('Rides'));
      await tester.pumpAndSettle();

      expect(find.text('Rides\nComing soon.'), findsOneWidget);
    });

    testWidgets('the other tabs are untouched by the Rides seam', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        ridesTabBuilder: (bikeId) => const Text('RIDES-CONTENT'),
      );

      // Service & Warranty keeps its content.
      expect(find.text('Log service'), findsOneWidget);

      // Document opens its content; Fuel keeps its placeholder.
      await tester.tap(find.text('Document'));
      await tester.pumpAndSettle();
      expect(find.text('Add document'), findsOneWidget);

      await tester.tap(find.text('Fuel'));
      await tester.pumpAndSettle();
      expect(find.text('Fuel\nComing soon.'), findsOneWidget);
    });
  });
}
