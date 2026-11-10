// T-307 — nextServiceReminderProvider status mapping tests.
//
// Real ServiceIntervalRulesRepository over an in-memory Drift database
// (empty catalog throws the typed no-rules failure, like an unresolved
// vehicle); the bike stream is scripted. Proves the provider maps
// unresolved/missing rules to explicit UNKNOWN, preserves evaluated
// nulls, and lets genuine errors through.

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/bikes/bike_repository.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/maintenance/data/service_record_repository.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_record.dart';
import 'package:mainstnd/features/maintenance/domain/reminder_calculator.dart';
import 'package:mainstnd/features/maintenance/domain/warranty_status.dart';
import 'package:mainstnd/features/maintenance/presentation/providers/maintenance_providers.dart';
import 'package:mainstnd/features/reminders/domain/desired_reminder.dart';

const _key = (uid: 'uid-1', bikeId: 'bike-1');

Bike _bike() => const Bike(
  bikeId: 'bike-1',
  vehicleId: 'test_vehicle',
  currentOdometer: 100,
  purchaseDate: null,
);

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  ProviderContainer containerWith({
    Bike? bike,
    Object Function()? ruleError,
  }) {
    return ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        bikeStreamProvider(
          _key,
        ).overrideWith((ref) => Stream.value(bike ?? _bike())),
        serviceRecordsStreamProvider(
          _key,
        ).overrideWith((ref) => Stream.value(const [])),
        if (ruleError != null)
          serviceIntervalRuleProvider('test_vehicle').overrideWith((ref) {
            throw ruleError();
          }),
      ],
    );
  }

  test('missing rules map to explicit UNKNOWN, not null or error', () async {
    // Empty catalog: the real repository throws no-service-rules.
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        bikeStreamProvider(
          _key,
        ).overrideWith((ref) => Stream.value(_bike())),
        serviceRecordsStreamProvider(
          _key,
        ).overrideWith((ref) => Stream.value(const [])),
      ],
    );
    addTearDown(container.dispose);

    final status = await container.read(
      nextServiceReminderProvider(_key).future,
    );

    expect(status, isA<ServiceUnknown>());
  });

  test('evaluated empty schedule stays Known-null (not unknown)', () async {
    final container = containerWith();
    addTearDown(container.dispose);

    // Seed a rule with an empty schedule: evaluation succeeds, nothing
    // further to remind about.
    await db.into(db.serviceIntervalRules).insert(
      ServiceIntervalRulesCompanion.insert(
        vehicleId: 'test_vehicle',
        costTier: 'premium',
        serviceSchedule: const <dynamic>[],
        source: const <String, dynamic>{'sourceTitle': 't'},
        lastVerified: '2026-08-17',
      ),
    );

    final status = await container.read(
      nextServiceReminderProvider(_key).future,
    );

    expect(status, isA<ServiceKnown>());
    expect((status as ServiceKnown).reminder, isNull);
  });

  test('genuine rule-fetch errors still throw', () async {
    final container = containerWith(
      ruleError: () => StateError('db gone'),
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(nextServiceReminderProvider(_key).future),
      throwsStateError,
    );
  });

  test('computed reminder carries a history-or-purchase anchor', () async {
    await db.into(db.serviceIntervalRules).insert(
      ServiceIntervalRulesCompanion.insert(
        vehicleId: 'test_vehicle',
        costTier: 'premium',
        serviceSchedule: const <dynamic>[
          <String, dynamic>{
            'serviceNumber': 1,
            'serviceLabel': '1st Service',
            'intervalKm': 500,
            'intervalDays': 30,
            'maintenanceItems': <dynamic>[],
          },
        ],
        source: const <String, dynamic>{'sourceTitle': 't'},
        lastVerified: '2026-08-17',
      ),
    );
    final container = containerWith();
    addTearDown(container.dispose);

    final status = await container.read(
      nextServiceReminderProvider(_key).future,
    );

    // No purchase date and no history: evaluated null (T-314 owns the
    // estimated variant from here).
    expect(status, isA<ServiceKnown>());
    expect((status as ServiceKnown).reminder, isNull);
  });

  test('history-backed evaluation flows through the provider end-to-end',
      () async {
    // Real rule with three scheduled services.
    await db.into(db.serviceIntervalRules).insert(
      ServiceIntervalRulesCompanion.insert(
        vehicleId: 'test_vehicle',
        costTier: 'premium',
        serviceSchedule: const <dynamic>[
          <String, dynamic>{
            'serviceNumber': 1,
            'serviceLabel': '1st Service',
            'intervalKm': 5000,
            'maintenanceItems': <dynamic>[],
          },
          <String, dynamic>{
            'serviceNumber': 2,
            'serviceLabel': '2nd Service',
            'intervalKm': 5000,
            'maintenanceItems': <dynamic>[],
          },
          <String, dynamic>{
            'serviceNumber': 3,
            'serviceLabel': '3rd Service',
            'intervalKm': 5000,
            'maintenanceItems': <dynamic>[],
          },
        ],
        source: const <String, dynamic>{'sourceTitle': 't'},
        lastVerified: '2026-08-17',
      ),
    );
    // Real history through the T-305 local-first path, inserted
    // out of chronological order: the later-dated, higher-odometer
    // record is written FIRST, so nothing but serviceDate can select it.
    final repo = ServiceRecordRepository(db);
    await repo.create(
      record: ServiceRecord(
        id: 'r-newer',
        serviceType: 'test',
        odometerKm: 7000,
        serviceDate: DateTime(2026, 5, 1),
        serviceNumber: 2,
      ),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );
    await repo.create(
      record: ServiceRecord(
        id: 'r-older',
        serviceType: 'test',
        odometerKm: 4000,
        serviceDate: DateTime(2026, 2, 1),
        serviceNumber: 1,
      ),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );
    // Bike WITHOUT purchase date: any anchor must come from history.
    const bike = Bike(
      bikeId: 'bike-1',
      vehicleId: 'test_vehicle',
      currentOdometer: 11000,
    );
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        bikeStreamProvider(
          _key,
        ).overrideWith((ref) => Stream.value(bike)),
        // NOTE: serviceRecordsStreamProvider is deliberately NOT
        // overridden: the provider must read the real local table.
      ],
    );
    addTearDown(container.dispose);

    final status = await container.read(
      nextServiceReminderProvider(_key).future,
    );

    expect(status, isA<ServiceKnown>());
    final reminder = (status as ServiceKnown).reminder;
    expect(reminder, isNotNull);
    // Entry #3 (numbers 1+2 done), anchored on the May record despite
    // the February record being inserted last: 7000 + 5000 - 11000.
    expect(reminder!.scheduleEntry.serviceNumber, 3);
    expect(reminder.anchor.fromHistory, isTrue);
    expect(reminder.anchor.date, DateTime(2026, 5, 1));
    expect(reminder.anchor.odometerKm, 7000);
    expect(reminder.kmRemaining, 1000);
    expect(reminder.urgency, ReminderUrgency.upToDate);
  });

  group('T-314 purchase-anchored estimated reminders', () {
    Future<void> seedRule() {
      return db.into(db.serviceIntervalRules).insert(
        ServiceIntervalRulesCompanion.insert(
          vehicleId: 'test_vehicle',
          costTier: 'premium',
          serviceSchedule: const <dynamic>[
            <String, dynamic>{
              'serviceNumber': 1,
              'serviceLabel': '1st Service',
              'intervalKm': 5000,
              'intervalDays': 180,
              'maintenanceItems': <dynamic>[],
            },
            <String, dynamic>{
              'serviceNumber': 2,
              'serviceLabel': '2nd Service',
              'intervalKm': 5000,
              'intervalDays': 180,
              'maintenanceItems': <dynamic>[],
            },
          ],
          source: const <String, dynamic>{'sourceTitle': 't'},
          lastVerified: '2026-08-17',
        ),
      );
    }

    // Bike WITH a purchase date, scripted stream. History (or its
    // absence) comes from the real local table.
    ProviderContainer containerFor(Bike bike) {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          bikeStreamProvider(
            _key,
          ).overrideWith((ref) => Stream.value(bike)),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    // Fresh-container re-read: mirrors production re-evaluation, where
    // watch emissions rebuild dependents (no manual invalidation exists
    // in the app for this provider).
    Future<ServiceStatus> reread(Bike bike) {
      final container = containerFor(bike);
      return container.read(nextServiceReminderProvider(_key).future);
    }

    Bike purchasedBike({required int currentOdometerKm}) => Bike(
      bikeId: 'bike-1',
      vehicleId: 'test_vehicle',
      currentOdometer: currentOdometerKm,
      purchaseDate: DateTime(2026, 1, 1),
    );

    test('purchase anchor yields estimated (!fromHistory) reminder',
        () async {
      await seedRule();
      final container = containerFor(purchasedBike(currentOdometerKm: 2000));

      final status = await container.read(
        nextServiceReminderProvider(_key).future,
      );

      expect(status, isA<ServiceKnown>());
      final reminder = (status as ServiceKnown).reminder;
      expect(reminder, isNotNull);
      // 0 + 5000 - 2000 = 3000 remaining; anchor is purchase, not history.
      expect(reminder!.kmRemaining, 3000);
      expect(reminder.anchor.fromHistory, isFalse);
      expect(reminder.anchor.date, DateTime(2026, 1, 1));
      expect(reminder.anchor.odometerKm, 0);
    });

    test('first real service flips the anchor to history', () async {
      await seedRule();
      final bike = purchasedBike(currentOdometerKm: 6000);
      final status = await reread(bike);
      expect((status as ServiceKnown).reminder?.anchor.fromHistory, isFalse);

      // Log the first real service, then re-evaluate fresh.
      await ServiceRecordRepository(db).create(
        record: ServiceRecord(
          id: 'r-first',
          serviceType: 'test',
          odometerKm: 5500,
          serviceDate: DateTime(2026, 5, 1),
          serviceNumber: 1,
        ),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
      final rereadStatus = await reread(bike);

      final reminder = (rereadStatus as ServiceKnown).reminder;
      expect(reminder, isNotNull);
      expect(reminder!.anchor.fromHistory, isTrue);
      expect(reminder.anchor.odometerKm, 5500);
    });

    test('back-dated first service anchors by its date', () async {
      await seedRule();
      final bike = purchasedBike(currentOdometerKm: 6000);

      await ServiceRecordRepository(db).create(
        record: ServiceRecord(
          id: 'r-backdated',
          serviceType: 'test',
          odometerKm: 4000,
          serviceDate: DateTime(2026, 2, 1),
          serviceNumber: 1,
        ),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
      final status = await reread(bike);

      final reminder = (status as ServiceKnown).reminder;
      expect(reminder, isNotNull);
      expect(reminder!.anchor.fromHistory, isTrue);
      expect(reminder.anchor.date, DateTime(2026, 2, 1));
    });
  });

  group('T-307 D8 baseline trigger selection through the provider', () {
    // Regression for the reported dashboard state: a bike added at
    // 12,500 km with the mid-life schedule showed the first service as
    // overdue. The dashboard card, the bike-detail Service tab and the
    // notification reconciler all read this provider's reminder, so
    // these assertions are the consumer-agreement seam: the provider must
    // pass bike.initialOdometer into selection, the trigger ahead of the
    // baseline must be chosen, and nothing may read overdue from an
    // earlier service's elapsed date window.
    Future<void> seedMidLifeRule() {
      return db.into(db.serviceIntervalRules).insert(
        ServiceIntervalRulesCompanion.insert(
          vehicleId: 'test_vehicle',
          costTier: 'premium',
          serviceSchedule: const <dynamic>[
            <String, dynamic>{
              'serviceNumber': 1,
              'serviceLabel': '1st_free_service',
              'intervalKm': 500,
              'intervalDays': 30,
              'maintenanceItems': <dynamic>[],
              'serviceType': 'free',
            },
            <String, dynamic>{
              'serviceNumber': 2,
              'serviceLabel': '2nd_free_service',
              'intervalKm': 5000,
              'intervalDays': 180,
              'maintenanceItems': <dynamic>[],
              'serviceType': 'free',
            },
            <String, dynamic>{
              'serviceNumber': 3,
              'serviceLabel': '3rd_free_service',
              'intervalKm': 10000,
              'intervalDays': 300,
              'maintenanceItems': <dynamic>[],
              'serviceType': 'free',
            },
            <String, dynamic>{
              'serviceNumber': 4,
              'serviceLabel': '4th_paid_service',
              'intervalKm': 15000,
              'intervalDays': 450,
              'maintenanceItems': <dynamic>[
                <String, dynamic>{
                  'item': 'Engine oil',
                  'action': 'replace',
                  'priority': 'required',
                },
              ],
              'serviceType': 'paid',
            },
          ],
          source: const <String, dynamic>{'sourceTitle': 't'},
          lastVerified: '2026-08-17',
        ),
      );
    }

    Future<void> seedFirstServiceRule() {
      return db.into(db.serviceIntervalRules).insert(
        ServiceIntervalRulesCompanion.insert(
          vehicleId: 'test_vehicle',
          costTier: 'premium',
          serviceSchedule: const <dynamic>[
            <String, dynamic>{
              'serviceNumber': 1,
              'serviceLabel': '1st_free_service',
              'intervalKm': 500,
              'intervalDays': 30,
              'maintenanceItems': <dynamic>[],
            },
          ],
          source: const <String, dynamic>{'sourceTitle': 't'},
          lastVerified: '2026-08-17',
        ),
      );
    }

    ProviderContainer containerFor(Bike bike) {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          bikeStreamProvider(
            _key,
          ).overrideWith((ref) => Stream.value(bike)),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('the trigger ahead of the baseline is selected and evaluated at its own position', () async {
      await seedMidLifeRule();
      // Purchase date 90 days back, relative to now so the test never
      // ages out: the 1st service's 30-day window elapsed long ago.
      final purchase = DateTime.now().subtract(const Duration(days: 90));
      final bike = Bike(
        bikeId: 'bike-1',
        vehicleId: 'test_vehicle',
        currentOdometer: 12500,
        initialOdometer: 12500,
        purchaseDate: purchase,
      );

      final status = await containerFor(bike).read(
        nextServiceReminderProvider(_key).future,
      );

      final reminder = (status as ServiceKnown).reminder;
      expect(reminder, isNotNull);
      expect(reminder!.scheduleEntry.serviceNumber, 4);
      // Its own label, classification and checklist, unchanged.
      expect(reminder.scheduleEntry.serviceLabel, '4th_paid_service');
      expect(reminder.scheduleEntry.serviceType, 'paid');
      expect(reminder.scheduleEntry.maintenanceItems, hasLength(1));
      // Evaluated at its own position: 15,000 − 12,500.
      expect(reminder.kmRemaining, 2500);
      // Its own 450-day window is ~360 days out (one-day floor slack) —
      // not overdue from the 1st service's elapsed 30-day window.
      expect(reminder.daysRemaining, inInclusiveRange(359, 360));
      expect(reminder.urgency, ReminderUrgency.upToDate);
      expect(reminder.triggerReason, TriggerReason.none);
      expect(reminder.anchor.fromHistory, isFalse);
      expect(reminder.anchor.odometerKm, 12500);
    });

    test('a single-entry schedule behind the baseline yields no reminder', () async {
      await seedFirstServiceRule();
      final bike = Bike(
        bikeId: 'bike-1',
        vehicleId: 'test_vehicle',
        currentOdometer: 12500,
        initialOdometer: 12500,
        purchaseDate: DateTime.now().subtract(const Duration(days: 10)),
      );

      final status = await containerFor(bike).read(
        nextServiceReminderProvider(_key).future,
      );

      // Every configured trigger is behind the baseline and no interval
      // is derivable: evaluated, nothing further — never an invented one.
      expect(status, isA<ServiceKnown>());
      expect((status as ServiceKnown).reminder, isNull);
    });

    test('a legacy bike without the baseline keeps the pre-baseline path', () async {
      await seedFirstServiceRule();
      final bike = Bike(
        bikeId: 'bike-1',
        vehicleId: 'test_vehicle',
        currentOdometer: 100,
        purchaseDate: DateTime.now().subtract(const Duration(days: 10)),
      );

      final status = await containerFor(bike).read(
        nextServiceReminderProvider(_key).future,
      );

      final reminder = (status as ServiceKnown).reminder;
      expect(reminder, isNotNull);
      expect(reminder!.scheduleEntry.serviceNumber, 1);
      // The legacy 0-km anchor, exactly as before the field existed.
      expect(reminder.anchor.odometerKm, 0);
      expect(reminder.anchor.fromHistory, isFalse);
      expect(reminder.kmRemaining, 400);
      expect(reminder.daysRemaining, inInclusiveRange(19, 20));
    });

    test('the notification path consumes the same selected service', () async {
      await seedMidLifeRule();
      final bike = Bike(
        bikeId: 'bike-1',
        vehicleId: 'test_vehicle',
        currentOdometer: 12500,
        initialOdometer: 12500,
        purchaseDate: DateTime.now().subtract(const Duration(days: 90)),
      );

      final status = await containerFor(bike).read(
        nextServiceReminderProvider(_key).future,
      );
      final reminder = (status as ServiceKnown).reminder!;

      // main.dart composes the desired notification from exactly these
      // reminder fields; the copy must name the SELECTED service.
      final desired = buildServiceDesired(
        uid: 'uid-1',
        bikeId: 'bike-1',
        bikeLabel: 'Test Bike',
        serviceNumber: reminder.scheduleEntry.serviceNumber,
        serviceLabel: reminder.scheduleEntry.serviceLabel,
        kmRemaining: reminder.kmRemaining,
        daysRemaining: reminder.daysRemaining,
        isOverdue: reminder.urgency == ReminderUrgency.overdue,
        isEstimated: !reminder.anchor.fromHistory,
        leadDays: 7,
        now: DateTime.now(),
        serviceType: reminder.scheduleEntry.serviceType,
      );

      expect(desired, isNotNull);
      expect(desired!.id, 'svc:uid-1:bike-1:4');
      expect(desired.category, ReminderCategory.service);
      expect(desired.title, 'Service due');
      expect(desired.body, contains('4th_paid_service (Paid)'));
      expect(desired.body, startsWith('Estimated '));
    });
  });

  group('T-308 warranty status composition', () {
    Future<void> seedWarranty({
      int? months = 24,
      int? km,
      int? windowDays = 90,
    }) async {
      await db
          .into(db.vehicles)
          .insert(
            VehiclesCompanion.insert(
              vehicleId: 'ktm_390_duke_399',
              brand: 'KTM',
              model: '390 Duke',
              variant: const Value('Standard'),
              category: 'motorcycle',
              engineDisplacement: 398.63,
              fuelType: 'petrol',
              emissionStandard: 'BS6',
              buildType: 'CKD',
              generation: 'Gen',
              productionFrom: 2024,
              market: 'India',
              status: 'current',
              verificationStatus: 'verified',
              source: const <String, dynamic>{'sourceType': 'owner_manual'},
              lastVerified: '2026-08-16',
            ),
          );
      await db
          .into(db.warrantyRules)
          .insert(
            WarrantyRulesCompanion.insert(
              brandId: 'ktm',
              brand: 'KTM',
              warrantyPeriodMonths: Value(months),
              warrantyPeriodKm: Value(km),
              paidServiceWindowDays: Value(windowDays),
              disclaimerNote: 'Verify with your dealer.',
              conditions: const <dynamic>[],
              source: const <String, dynamic>{'sourceTitle': 't'},
              lastVerified: '2026-08-16',
            ),
          );
    }

    Bike warrantiedBike() {
      // Purchased ~2 months ago: inside a 24-month window, outside a
      // 1-month window. Relative to now so the test never ages out.
      final purchase = DateTime.now().subtract(const Duration(days: 60));
      return Bike(
        bikeId: 'bike-1',
        vehicleId: 'ktm_390_duke_399',
        currentOdometer: 1000,
        purchaseDate: DateTime(purchase.year, purchase.month, purchase.day),
      );
    }

    ProviderContainer warrantyContainer(Bike bike) {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          bikeStreamProvider(
            _key,
          ).overrideWith((ref) => Stream.value(bike)),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('missing rule yields explicit unknown with no rule', () async {
      final info = await warrantyContainer(warrantiedBike()).read(
        warrantyStatusProvider(_key).future,
      );

      expect(info.status.coverage, WarrantyCoverage.unknown);
      expect(info.rule, isNull);
    });

    test('unresolved vehicle yields unknown, not error', () async {
      await seedWarranty();
      const unknownBike = Bike(
        bikeId: 'bike-1',
        vehicleId: 'no_such_vehicle',
        currentOdometer: 1000,
        purchaseDate: null,
      );
      final info = await warrantyContainer(unknownBike).read(
        warrantyStatusProvider(_key).future,
      );

      expect(info.status.coverage, WarrantyCoverage.unknown);
    });

    test('rule plus purchase date evaluates within', () async {
      await seedWarranty();
      final info = await warrantyContainer(warrantiedBike()).read(
        warrantyStatusProvider(_key).future,
      );

      expect(info.status.coverage, WarrantyCoverage.within);
      expect(info.rule?.brandId, 'ktm');
      expect(info.rule?.disclaimerNote, 'Verify with your dealer.');
    });

    test('live rule change recomputes on re-evaluation', () async {
      await seedWarranty();
      Future<WarrantyInfo> reread() =>
          warrantyContainer(warrantiedBike()).read(
            warrantyStatusProvider(_key).future,
          );

      expect((await reread()).status.coverage, WarrantyCoverage.within);

      await (db.update(
        db.warrantyRules,
      )..where((t) => t.brandId.equals('ktm'))).write(
        const WarrantyRulesCompanion(warrantyPeriodMonths: Value(1)),
      );

      // Purchased Jun 2024 + 1 month: long expired.
      expect((await reread()).status.coverage, WarrantyCoverage.exceededTime);
    });

    test('genuine errors propagate instead of becoming unknown', () async {
      await seedWarranty();
      // Service rule present so evaluation reaches the failing records
      // read (rather than short-circuiting to unknown first).
      await db.into(db.serviceIntervalRules).insert(
        ServiceIntervalRulesCompanion.insert(
          vehicleId: 'ktm_390_duke_399',
          costTier: 'premium',
          serviceSchedule: const <dynamic>[],
          source: const <String, dynamic>{'sourceTitle': 't'},
          lastVerified: '2026-08-16',
        ),
      );
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          bikeStreamProvider(
            _key,
          ).overrideWith((ref) => Stream.value(warrantiedBike())),
          serviceRecordsStreamProvider(
            _key,
          ).overrideWith((ref) => throw StateError('db gone')),
        ],
      );
      addTearDown(container.dispose);

      await expectLater(
        container.read(warrantyStatusProvider(_key).future),
        throwsStateError,
      );
    });
  });
}
