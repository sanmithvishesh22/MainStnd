import 'package:flutter_test/flutter_test.dart';

import 'package:mainstnd/features/maintenance/domain/models/service_interval_rule.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_record.dart';
import 'package:mainstnd/features/maintenance/domain/reminder_calculator.dart';

void main() {
  final calculator = const ReminderCalculator();

  ServiceScheduleEntry entry({
    int serviceNumber = 1,
    int? intervalKm,
    int? intervalDays,
  }) {
    return ServiceScheduleEntry(
      serviceNumber: serviceNumber,
      serviceLabel: 'Service #$serviceNumber',
      intervalKm: intervalKm,
      intervalDays: intervalDays,
      maintenanceItems: const [],
    );
  }

  group('computeReminder — trigger detection', () {
    test('not yet due when both km and days remain', () {
      final result = calculator.computeReminder(
        entry: entry(intervalKm: 3000, intervalDays: 90),
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 1000,
        now: DateTime(2026, 1, 30),
      );
      expect(result.urgency, ReminderUrgency.upcoming);
      expect(result.triggerReason, TriggerReason.none);
      expect(result.kmRemaining, 2000);
      expect(result.daysRemaining, 61);
    });

    test('due by mileage only', () {
      final result = calculator.computeReminder(
        entry: entry(intervalKm: 3000, intervalDays: 365),
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 3100,
        now: DateTime(2026, 1, 15),
      );
      expect(result.urgency, ReminderUrgency.due);
      expect(result.triggerReason, TriggerReason.mileage);
    });

    test('due by time only', () {
      final result = calculator.computeReminder(
        entry: entry(intervalKm: 10000, intervalDays: 30),
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 500,
        now: DateTime(2026, 2, 5),
      );
      expect(result.urgency, ReminderUrgency.due);
      expect(result.triggerReason, TriggerReason.time);
    });

    test('both triggers fire simultaneously', () {
      final result = calculator.computeReminder(
        entry: entry(intervalKm: 3000, intervalDays: 30),
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 3200,
        now: DateTime(2026, 2, 5),
      );
      expect(result.triggerReason, TriggerReason.both);
    });

    test('escalates to overdue past the km buffer', () {
      final result = calculator.computeReminder(
        entry: entry(intervalKm: 3000, intervalDays: null),
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 3000 + ReminderCalculator.overdueKmBuffer,
        now: DateTime(2026, 1, 15),
      );
      expect(result.urgency, ReminderUrgency.overdue);
    });

    test('escalates to overdue past the days buffer', () {
      final purchaseDate = DateTime(2026, 1, 1);
      final dueDate = purchaseDate.add(const Duration(days: 30));
      final now = dueDate.add(Duration(days: ReminderCalculator.overdueDaysBuffer));
      final result = calculator.computeReminder(
        entry: entry(intervalKm: null, intervalDays: 30),
        purchaseDate: purchaseDate,
        currentOdometerKm: 0,
        now: now,
      );
      expect(result.urgency, ReminderUrgency.overdue);
    });

    test('null intervalKm means mileage never triggers', () {
      final result = calculator.computeReminder(
        entry: entry(intervalKm: null, intervalDays: 365),
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 999999,
        now: DateTime(2026, 1, 2),
      );
      expect(result.kmRemaining, isNull);
      expect(result.triggerReason, TriggerReason.none);
    });
  });

  group('nextDueEntry', () {
    final schedule = [
      entry(serviceNumber: 1, intervalKm: 500),
      entry(serviceNumber: 2, intervalKm: 3000),
      entry(serviceNumber: 3, intervalKm: 6000),
    ];
    final rule = ServiceIntervalRule(
      vehicleId: 'test_vehicle',
      costTier: 'mid-range',
      serviceSchedule: schedule,
      // T-112 made both required. The calculator reads neither — it takes the
      // schedule and nothing else — so they are here to satisfy the
      // constructor, not to be asserted on.
      source: const <String, dynamic>{'sourceTitle': 'test manual'},
      lastVerified: '2026-08-17',
    );

    ServiceRecord record({required int odometerKm, int? serviceNumber, DateTime? date}) {
      return ServiceRecord(
        id: 'r',
        serviceType: 'test',
        odometerKm: odometerKm,
        serviceDate: date ?? DateTime(2026, 1, 1),
        serviceNumber: serviceNumber,
      );
    }

    test('returns the first service when no records exist', () {
      final result = calculator.nextDueEntry(rule: rule, records: []);
      expect(result?.serviceNumber, 1);
    });

    test('uses explicit serviceNumber when present', () {
      final result = calculator.nextDueEntry(
        rule: rule,
        records: [record(odometerKm: 500, serviceNumber: 1)],
      );
      expect(result?.serviceNumber, 2);
    });

    test('falls back to completed count when serviceNumber is absent', () {
      final result = calculator.nextDueEntry(
        rule: rule,
        records: [
          record(odometerKm: 500),
          record(odometerKm: 3000),
        ],
      );
      expect(result?.serviceNumber, 3);
    });

    test('returns null once every scheduled service is completed', () {
      final result = calculator.nextDueEntry(
        rule: rule,
        records: [record(odometerKm: 6000, serviceNumber: 3)],
      );
      expect(result, isNull);
    });

    test('returns null for an empty schedule', () {
      final emptyRule = ServiceIntervalRule(
        vehicleId: 'test_vehicle',
        costTier: 'mid-range',
        serviceSchedule: const [],
        source: const <String, dynamic>{'sourceTitle': 'test manual'},
        lastVerified: '2026-08-17',
      );
      final result = calculator.nextDueEntry(rule: emptyRule, records: []);
      expect(result, isNull);
    });
  });
}
