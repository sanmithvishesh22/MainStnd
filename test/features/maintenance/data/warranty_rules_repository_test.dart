// T-306 — warranty lookup and coverage-validation tests.
//
// In-memory Drift database seeded the way the hydrator writes rows.
// No Firestore, no network. Proves the one-convention lookup
// (vehicle → brand → slug → rule) and that every miss fails loudly
// with both identifiers named — never a silent nothing.

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/maintenance/data/warranty_rules_repository.dart';
import 'package:mainstnd/features/maintenance/domain/maintenance_failure.dart';
import 'package:mainstnd/features/maintenance/domain/models/warranty_rule.dart';

Future<void> _seedVehicle(
  AppDatabase db, {
  String vehicleId = 'ktm_390_duke_399',
  String brand = 'KTM',
}) {
  return db
      .into(db.vehicles)
      .insert(
        VehiclesCompanion.insert(
          vehicleId: vehicleId,
          brand: brand,
          model: '390 Duke',
          variant: const Value('Standard'),
          category: 'motorcycle',
          engineDisplacement: 398.63,
          fuelType: 'petrol',
          emissionStandard: 'BS6_PHASE_2',
          buildType: 'CKD',
          generation: '399cc Generation',
          productionFrom: 2024,
          market: 'India',
          status: 'current',
          verificationStatus: 'needs_review',
          source: const <String, dynamic>{'sourceType': 'owner_manual'},
          lastVerified: '2026-08-16',
        ),
      );
}

Future<void> _seedRule(
  AppDatabase db, {
  String brandId = 'ktm',
  String brand = 'KTM',
  int? months = 24,
  int? km,
  int? windowDays = 90,
}) {
  return db
      .into(db.warrantyRules)
      .insert(
        WarrantyRulesCompanion.insert(
          brandId: brandId,
          brand: brand,
          warrantyPeriodMonths: Value(months),
          warrantyPeriodKm: Value(km),
          paidServiceWindowDays: Value(windowDays),
          disclaimerNote: 'Verify with your dealer.',
          conditions: const <dynamic>[
            <String, dynamic>{
              'type': 'scheduled_service',
              'description': 'Missing a service may affect claims.',
              'severity': 'warranty_relevant',
            },
          ],
          source: const <String, dynamic>{
            'sourceUrl': 'https://www.ktm.com/en-in',
          },
          lastVerified: '2026-08-16',
        ),
      );
}

void main() {
  late AppDatabase db;
  late WarrantyRulesRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = WarrantyRulesRepository(db);
  });

  tearDown(() => db.close());

  group('brandSlug', () {
    test('lowercases single-word brands', () {
      expect(brandSlug('KTM'), 'ktm');
      expect(brandSlug('Bajaj'), 'bajaj');
    });

    test('collapses whitespace to single underscores', () {
      expect(brandSlug('Royal Enfield'), 'royal_enfield');
      expect(brandSlug('  Royal   Enfield  '), 'royal_enfield');
    });
  });

  group('fetchForVehicleId', () {
    test('seeded vehicle resolves to its brand rule with full conversion',
        () async {
      await _seedVehicle(db);
      await _seedRule(db);

      final rule = await repo.fetchForVehicleId('ktm_390_duke_399');

      expect(rule.brandId, 'ktm');
      expect(rule.brand, 'KTM');
      expect(rule.warrantyPeriodMonths, 24);
      expect(rule.warrantyPeriodKm, isNull);
      expect(rule.paidServiceWindowDays, 90);
      expect(rule.disclaimerNote, 'Verify with your dealer.');
      expect(rule.conditions.single.type, 'scheduled_service');
      expect(rule.source['sourceUrl'], 'https://www.ktm.com/en-in');
      expect(rule.lastVerified, '2026-08-16');
    });

    test('second seeded brand resolves independently', () async {
      await _seedVehicle(
        db,
        vehicleId: 'bajaj_pulsar_ns200',
        brand: 'Bajaj',
      );
      await _seedRule(
        db,
        brandId: 'bajaj',
        brand: 'Bajaj',
        months: 24,
        km: 24000,
        windowDays: 120,
      );

      final rule = await repo.fetchForVehicleId('bajaj_pulsar_ns200');

      expect(rule.brandId, 'bajaj');
      expect(rule.warrantyPeriodKm, 24000);
    });

    test('nonexistent vehicleId throws naming it', () async {
      try {
        await repo.fetchForVehicleId('no_such_bike_999');
        fail('expected WarrantyRuleFailure');
      } on WarrantyRuleFailure catch (e) {
        expect(e.code, 'warranty-vehicle-unknown');
        expect(e.ruleId, 'no_such_bike_999');
      }
    });

    test('brand without a rule throws naming vehicle and slug', () async {
      await _seedVehicle(db, vehicleId: 're_classic_350', brand: 'Royal Enfield');

      try {
        await repo.fetchForVehicleId('re_classic_350');
        fail('expected WarrantyRuleFailure');
      } on WarrantyRuleFailure catch (e) {
        expect(e.code, 'warranty-brand-uncovered');
        expect(e.ruleId, 're_classic_350');
        expect(e.expected, 'royal_enfield');
      }
    });
  });

  group('validateCoverage', () {
    test('good catalog validates with the rule count', () async {
      await _seedVehicle(db);
      await _seedRule(db);

      expect(await repo.validateCoverage(), 1);
    });

    test('rule id that is not the brand slug fails naming both', () async {
      await _seedVehicle(db);
      await _seedRule(db, brandId: 'KTM');

      try {
        await repo.validateCoverage();
        fail('expected WarrantyRuleFailure');
      } on WarrantyRuleFailure catch (e) {
        expect(e.code, 'warranty-id-mismatch');
        expect(e.ruleId, 'KTM');
        expect(e.expected, 'ktm');
      }
    });

    test('dangling brand with no vehicle fails naming both', () async {
      await _seedVehicle(db);
      await _seedRule(db, brandId: 'bogus', brand: 'Bogus');

      try {
        await repo.validateCoverage();
        fail('expected WarrantyRuleFailure');
      } on WarrantyRuleFailure catch (e) {
        expect(e.code, 'warranty-brand-dangling');
        expect(e.ruleId, 'bogus');
        expect(e.expected, 'Bogus');
      }
    });
  });

  group('fromMap', () {
    test('malformed conditions abort loudly', () {
      expect(
        () => WarrantyRule.fromMap('ktm', {
          'brand': 'KTM',
          'disclaimerNote': 'd',
          'conditions': 'not-a-list',
          'source': <String, dynamic>{},
          'lastVerified': '2026-08-16',
        }),
        throwsFormatException,
      );
    });

    test('missing brand aborts loudly', () {
      expect(
        () => WarrantyRule.fromMap('ktm', {
          'disclaimerNote': 'd',
          'source': <String, dynamic>{},
          'lastVerified': '2026-08-16',
        }),
        throwsA(anything),
      );
    });
  });
}
