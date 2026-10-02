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
