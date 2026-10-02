// T-308 — warranty-status computation tests.
//
// Pure unit tests: no database, no providers, no Firebase. The rule,
// purchase date, odometer, and T-307 reminder are plain inputs.

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_interval_rule.dart';
import 'package:mainstnd/features/maintenance/domain/models/warranty_rule.dart';
import 'package:mainstnd/features/maintenance/domain/reminder_calculator.dart';
import 'package:mainstnd/features/maintenance/domain/warranty_status.dart';

WarrantyRule _rule({
  int? months = 24,
  int? km,
  int? windowDays = 90,
}) => WarrantyRule(
  brandId: 'ktm',
  brand: 'KTM',
  warrantyPeriodMonths: months,
  warrantyPeriodKm: km,
  paidServiceWindowDays: windowDays,
  disclaimerNote: 'Verify with your dealer.',
  source: const <String, dynamic>{'sourceTitle': 't'},
  lastVerified: '2026-08-16',
);

ServiceScheduleEntry _entry() => const ServiceScheduleEntry(
  serviceNumber: 1,
  serviceLabel: '1st Service',
  intervalKm: 5000,
  intervalDays: 180,
  maintenanceItems: [],
);

ServiceReminder _reminder({int? daysRemaining}) => ServiceReminder(
  scheduleEntry: _entry(),
  urgency: ReminderUrgency.upToDate,
  triggerReason: TriggerReason.none,
  anchor: StatusAnchor(
    date: DateTime(2026, 1, 1),
    odometerKm: 0,
    fromHistory: false,
  ),
  daysRemaining: daysRemaining,
);

void main() {
  final purchase = DateTime(2024, 6, 15);

  group('coverage dimensions', () {
    test('within time warranty', () {
      final status = computeWarrantyStatus(
        rule: _rule(),
        purchaseDate: purchase,
        currentOdometerKm: 1000,
        reminder: _reminder(),
        now: DateTime(2025, 6, 1),
      );
      expect(status.coverage, WarrantyCoverage.within);
      expect(status.limitingLimit, isNull);
      expect(status.missedServiceRisk, isFalse);
    });

    test('time limit exceeded names time', () {
      final status = computeWarrantyStatus(
        rule: _rule(),
        purchaseDate: purchase,
        currentOdometerKm: 1000,
        reminder: _reminder(),
        now: DateTime(2026, 6, 16),
      );
      expect(status.coverage, WarrantyCoverage.exceededTime);
      expect(status.limitingLimit, WarrantyLimit.time);
    });

    test('exactly at time expiry is still within', () {
      final status = computeWarrantyStatus(
        rule: _rule(),
        purchaseDate: purchase,
        currentOdometerKm: 1000,
        reminder: _reminder(),
        now: DateTime(2026, 6, 15),
      );
      expect(status.coverage, WarrantyCoverage.within);
    });

    test('within mileage warranty', () {
      final status = computeWarrantyStatus(
        rule: _rule(km: 24000),
        purchaseDate: purchase,
        currentOdometerKm: 20000,
        reminder: _reminder(),
        now: DateTime(2025, 6, 1),
      );
      expect(status.coverage, WarrantyCoverage.within);
    });

    test('mileage limit exceeded names mileage', () {
      final status = computeWarrantyStatus(
        rule: _rule(km: 24000),
        purchaseDate: purchase,
        currentOdometerKm: 24001,
        reminder: _reminder(),
        now: DateTime(2025, 6, 1),
      );
      expect(status.coverage, WarrantyCoverage.exceededMileage);
      expect(status.limitingLimit, WarrantyLimit.mileage);
    });

    test('exactly at mileage limit is still within', () {
      final status = computeWarrantyStatus(
        rule: _rule(km: 24000),
        purchaseDate: purchase,
        currentOdometerKm: 24000,
        reminder: _reminder(),
        now: DateTime(2025, 6, 1),
      );
      expect(status.coverage, WarrantyCoverage.within);
    });

    test('time-only rule ignores mileage', () {
      final status = computeWarrantyStatus(
        rule: _rule(km: null),
        purchaseDate: purchase,
        currentOdometerKm: 999999,
        reminder: _reminder(),
        now: DateTime(2025, 6, 1),
      );
      expect(status.coverage, WarrantyCoverage.within);
    });

    test('mileage-only rule ignores time', () {
      final status = computeWarrantyStatus(
        rule: _rule(months: null, km: 24000),
        purchaseDate: purchase,
        currentOdometerKm: 1000,
        reminder: _reminder(),
        now: DateTime(2030, 1, 1),
      );
      expect(status.coverage, WarrantyCoverage.within);
    });

    test('both exceeded reports time first', () {
      final status = computeWarrantyStatus(
        rule: _rule(km: 24000),
        purchaseDate: purchase,
        currentOdometerKm: 999999,
        reminder: _reminder(),
        now: DateTime(2030, 1, 1),
      );
      expect(status.coverage, WarrantyCoverage.exceededTime);
      expect(status.limitingLimit, WarrantyLimit.time);
    });

    test('no usable limits is unknown', () {
      final status = computeWarrantyStatus(
        rule: _rule(months: null, km: null),
        purchaseDate: purchase,
        currentOdometerKm: 1000,
        reminder: _reminder(),
        now: DateTime(2025, 6, 1),
      );
      expect(status.coverage, WarrantyCoverage.unknown);
      expect(status.limitingLimit, isNull);
      expect(status.missedServiceRisk, isFalse);
    });

    test('null purchase date is unknown', () {
      final status = computeWarrantyStatus(
        rule: _rule(km: 24000),
        purchaseDate: null,
        currentOdometerKm: 1000,
        reminder: _reminder(),
        now: DateTime(2025, 6, 1),
      );
      expect(status.coverage, WarrantyCoverage.unknown);
    });

    test('null reminder still evaluates coverage', () {
      final status = computeWarrantyStatus(
        rule: _rule(),
        purchaseDate: purchase,
        currentOdometerKm: 1000,
        reminder: null,
        now: DateTime(2025, 6, 1),
      );
      expect(status.coverage, WarrantyCoverage.within);
      expect(status.missedServiceRisk, isFalse);
    });
  });

  group('missed-service risk', () {
    test('overdue within the window asserts no risk', () {
      final status = computeWarrantyStatus(
        rule: _rule(windowDays: 90),
        purchaseDate: purchase,
        currentOdometerKm: 1000,
        reminder: _reminder(daysRemaining: -10),
        now: DateTime(2025, 6, 1),
      );
      expect(status.missedServiceRisk, isFalse);
    });

    test('overdue beyond the window warns', () {
      final status = computeWarrantyStatus(
        rule: _rule(windowDays: 90),
        purchaseDate: purchase,
        currentOdometerKm: 1000,
        reminder: _reminder(daysRemaining: -91),
        now: DateTime(2025, 6, 1),
      );
      expect(status.missedServiceRisk, isTrue);
    });

    test('exactly at the window boundary asserts no risk', () {
      final status = computeWarrantyStatus(
        rule: _rule(windowDays: 90),
        purchaseDate: purchase,
        currentOdometerKm: 1000,
        reminder: _reminder(daysRemaining: -90),
        now: DateTime(2025, 6, 1),
      );
      expect(status.missedServiceRisk, isFalse);
    });

    test('null window asserts no risk', () {
      final status = computeWarrantyStatus(
        rule: _rule(windowDays: null),
        purchaseDate: purchase,
        currentOdometerKm: 1000,
        reminder: _reminder(daysRemaining: -500),
        now: DateTime(2025, 6, 1),
      );
      expect(status.missedServiceRisk, isFalse);
    });

    test('risk output never contains void language', () {
      // No void/invalid/cancelled string exists anywhere in this
      // computation's vocabulary: assert on the type surface instead
      // of matching text that must never be written.
      final status = computeWarrantyStatus(
        rule: _rule(windowDays: 1),
        purchaseDate: purchase,
        currentOdometerKm: 1000,
        reminder: _reminder(daysRemaining: -500),
        now: DateTime(2025, 6, 1),
      );
      expect(status.missedServiceRisk, isTrue);
      expect(status.coverage, isNot(WarrantyCoverage.unknown));
    });
  });
}
