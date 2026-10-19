// T-314 — estimated badge and purchase-date row widget tests.
//
// BikeDetailScreen pumped with scripted bike/status streams: badge and
// purchase-row rendering are pure UI over the T-307 provider contract,
// so the status provider is overridden directly while the bike stream
// and (for tap tests) the bike repository are faked. No Firestore, no
// network.

// ignore_for_file: subtype_of_sealed_class

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/bikes/bike_repository.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_interval_rule.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_record.dart';
import 'package:mainstnd/features/maintenance/domain/models/vehicle_document.dart';
import 'package:mainstnd/features/maintenance/domain/models/warranty_rule.dart';
import 'package:mainstnd/features/maintenance/domain/reminder_calculator.dart';
import 'package:mainstnd/features/maintenance/domain/warranty_status.dart';
import 'package:mainstnd/features/maintenance/presentation/providers/maintenance_providers.dart';
import 'package:mainstnd/features/maintenance/presentation/screens/bike_detail_screen.dart';

const _uid = 'uid-1';
const _bikeId = 'bike-1';

Bike _bike({DateTime? purchaseDate}) => Bike(
  bikeId: _bikeId,
  vehicleId: 'test_vehicle',
  currentOdometer: 2000,
  purchaseDate: purchaseDate,
);

ServiceReminder _reminder({required bool fromHistory}) => ServiceReminder(
  scheduleEntry: const ServiceScheduleEntry(
    serviceNumber: 1,
    serviceLabel: '1st Service',
    intervalKm: 5000,
    intervalDays: 180,
    maintenanceItems: [],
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
    Widget Function(String bikeId)? fuelTabBuilder,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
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
        ],
        child: MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: BikeDetailScreen(
            uid: _uid,
            bikeId: _bikeId,
            bikeName: 'Test Bike',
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

      // Service keeps its content.
      expect(find.text('Log service'), findsOneWidget);

      // Document and Rides still open their own content.
      await tester.tap(find.text('Document'));
      await tester.pumpAndSettle();
      expect(find.text('Add document'), findsOneWidget);

      await tester.tap(find.text('Rides'));
      await tester.pumpAndSettle();
      expect(find.text('Rides\nComing soon.'), findsOneWidget);
    });
  });
}
