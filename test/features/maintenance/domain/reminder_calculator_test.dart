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

  ServiceRecord record({
    required int odometerKm,
    int? serviceNumber,
    DateTime? date,
  }) {
    return ServiceRecord(
      id: 'r-$odometerKm-${serviceNumber ?? 'x'}',
      serviceType: 'test',
      odometerKm: odometerKm,
      serviceDate: date ?? DateTime(2026, 1, 1),
      serviceNumber: serviceNumber,
    );
  }

  group('computeStatus — trigger detection (purchase-anchored)', () {
    test('not yet due when both km and days remain', () {
      final result = calculator.computeStatus(
        entry: entry(intervalKm: 3000, intervalDays: 90),
        records: const [],
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 1000,
        now: DateTime(2026, 1, 30),
      );
      expect(result?.urgency, ReminderUrgency.upToDate);
      expect(result?.triggerReason, TriggerReason.none);
      expect(result?.kmRemaining, 2000);
      expect(result?.daysRemaining, 61);
      expect(result?.anchor.fromHistory, isFalse);
    });

    test('due soon by mileage only', () {
      final result = calculator.computeStatus(
        entry: entry(intervalKm: 3000, intervalDays: 365),
        records: const [],
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 2600,
        now: DateTime(2026, 1, 15),
      );
      expect(result?.urgency, ReminderUrgency.dueSoon);
      expect(result?.triggerReason, TriggerReason.none);
      expect(result?.kmRemaining, 400);
    });

    test('due soon upper boundary holds to the window edge', () {
      final atEdge = calculator.computeStatus(
        entry: entry(intervalKm: 3000, intervalDays: null),
        records: const [],
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 2500,
        now: DateTime(2026, 1, 15),
      );
      expect(atEdge?.kmRemaining, 500);
      expect(atEdge?.urgency, ReminderUrgency.dueSoon);

      final pastEdge = calculator.computeStatus(
        entry: entry(intervalKm: 3000, intervalDays: null),
        records: const [],
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 2499,
        now: DateTime(2026, 1, 15),
      );
      expect(pastEdge?.kmRemaining, 501);
      expect(pastEdge?.urgency, ReminderUrgency.upToDate);
    });

    test('due soon by time only, lower boundary at zero', () {
      final result = calculator.computeStatus(
        entry: entry(intervalKm: null, intervalDays: 30),
        records: const [],
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 0,
        now: DateTime(2026, 1, 31),
      );
      expect(result?.daysRemaining, 0);
      expect(result?.urgency, ReminderUrgency.dueSoon);
      expect(result?.triggerReason, TriggerReason.time);
    });

    test('overdue transition fires past zero', () {
      final result = calculator.computeStatus(
        entry: entry(intervalKm: 3000, intervalDays: 365),
        records: const [],
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 3100,
        now: DateTime(2026, 1, 15),
      );
      expect(result?.urgency, ReminderUrgency.dueSoon);
      expect(result?.triggerReason, TriggerReason.mileage);
    });

    test('due by time only', () {
      final result = calculator.computeStatus(
        entry: entry(intervalKm: 10000, intervalDays: 30),
        records: const [],
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 500,
        now: DateTime(2026, 2, 5),
      );
      expect(result?.urgency, ReminderUrgency.dueSoon);
      expect(result?.triggerReason, TriggerReason.time);
    });

    test('both triggers fire simultaneously', () {
      final result = calculator.computeStatus(
        entry: entry(intervalKm: 3000, intervalDays: 30),
        records: const [],
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 3200,
        now: DateTime(2026, 2, 5),
      );
      expect(result?.triggerReason, TriggerReason.both);
    });

    test('escalates to overdue past the km buffer', () {
      final result = calculator.computeStatus(
        entry: entry(intervalKm: 3000, intervalDays: null),
        records: const [],
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 3000 + ReminderCalculator.overdueKmBuffer,
        now: DateTime(2026, 1, 15),
      );
      expect(result?.urgency, ReminderUrgency.overdue);
    });

    test('escalates to overdue past the days buffer', () {
      final purchaseDate = DateTime(2026, 1, 1);
      final dueDate = purchaseDate.add(const Duration(days: 30));
      final now =
          dueDate.add(Duration(days: ReminderCalculator.overdueDaysBuffer));
      final result = calculator.computeStatus(
        entry: entry(intervalKm: null, intervalDays: 30),
        records: const [],
        purchaseDate: purchaseDate,
        currentOdometerKm: 0,
        now: now,
      );
      expect(result?.urgency, ReminderUrgency.overdue);
    });

    test('null intervalKm means mileage never triggers', () {
      final result = calculator.computeStatus(
        entry: entry(intervalKm: null, intervalDays: 365),
        records: const [],
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 999999,
        now: DateTime(2026, 1, 2),
      );
      expect(result?.kmRemaining, isNull);
      expect(result?.triggerReason, TriggerReason.none);
    });

    test('computeReminder delegates as the purchase-anchored path', () {
      final result = calculator.computeReminder(
        entry: entry(intervalKm: 3000, intervalDays: 90),
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 1000,
        now: DateTime(2026, 1, 30),
      );
      expect(result?.urgency, ReminderUrgency.upToDate);
      expect(result?.kmRemaining, 2000);
      expect(result?.anchor.fromHistory, isFalse);
    });
  });

  group('computeStatus — history anchoring', () {
    test('latest service by date anchors, not insertion order', () {
      final result = calculator.computeStatus(
        entry: entry(serviceNumber: 2, intervalKm: 3000, intervalDays: null),
        records: [
          record(odometerKm: 3000, serviceNumber: 1, date: DateTime(2026, 3, 1)),
          record(odometerKm: 1000, serviceNumber: 1, date: DateTime(2026, 1, 5)),
        ],
        purchaseDate: DateTime(2025, 12, 1),
        // Anchored at odo 3000 (March record) even though it was
        // inserted first: 3000 + 3000 - 5500 = 500 remaining.
        currentOdometerKm: 5500,
        now: DateTime(2026, 6, 1),
      );
      expect(result?.kmRemaining, 500);
      expect(result?.anchor.fromHistory, isTrue);
      expect(result?.anchor.odometerKm, 3000);
    });

    test('multiple records for the same service use the latest date', () {
      final result = calculator.computeStatus(
        entry: entry(serviceNumber: 2, intervalKm: 3000, intervalDays: null),
        records: [
          record(odometerKm: 2900, serviceNumber: 1, date: DateTime(2026, 4, 1)),
          record(odometerKm: 3100, serviceNumber: 1, date: DateTime(2026, 2, 1)),
        ],
        purchaseDate: DateTime(2025, 12, 1),
        currentOdometerKm: 5900,
        now: DateTime(2026, 6, 1),
      );
      // April record (odo 2900) anchors despite the lower-odo February
      // record being inserted later in the list.
      expect(result?.anchor.odometerKm, 2900);
      expect(result?.kmRemaining, 0);
      expect(result?.urgency, ReminderUrgency.dueSoon);
    });

    test('back-dated lower-odometer service reorders the anchor', () {
      final result = calculator.computeStatus(
        entry: entry(serviceNumber: 2, intervalKm: 3000, intervalDays: null),
        records: [
          record(odometerKm: 5000, serviceNumber: 1, date: DateTime(2026, 5, 1)),
          // Back-fill: older date, lower reading — legal T-305 input.
          record(odometerKm: 4800, serviceNumber: 1, date: DateTime(2026, 2, 1)),
        ],
        purchaseDate: DateTime(2025, 12, 1),
        currentOdometerKm: 7900,
        now: DateTime(2026, 6, 1),
      );
      // May record anchors (latest date): 5000 + 3000 - 7900 = 100.
      expect(result?.anchor.odometerKm, 5000);
      expect(result?.kmRemaining, 100);
      expect(result?.urgency, ReminderUrgency.dueSoon);
    });

    test('unnumbered recent work anchors when no exact predecessor exists',
        () {
      final result = calculator.computeStatus(
        entry: entry(serviceNumber: 3, intervalKm: 3000, intervalDays: null),
        records: [
          record(odometerKm: 1000, serviceNumber: 1, date: DateTime(2026, 1, 5)),
          record(odometerKm: 4000, date: DateTime(2026, 4, 1)),
        ],
        purchaseDate: DateTime(2025, 12, 1),
        currentOdometerKm: 6900,
        now: DateTime(2026, 6, 1),
      );
      expect(result?.anchor.odometerKm, 4000);
      expect(result?.anchor.fromHistory, isTrue);
      expect(result?.kmRemaining, 100);
    });

    test('future-numbered records never anchor an earlier entry', () {
      final result = calculator.computeStatus(
        entry: entry(serviceNumber: 2, intervalKm: 3000, intervalDays: null),
        records: [
          record(odometerKm: 9000, serviceNumber: 5, date: DateTime(2026, 5, 1)),
        ],
        purchaseDate: DateTime(2025, 12, 1),
        currentOdometerKm: 2000,
        now: DateTime(2026, 6, 1),
      );
      // Falls back to purchase: 0 + 3000 - 2000 = 1000.
      expect(result?.anchor.fromHistory, isFalse);
      expect(result?.kmRemaining, 1000);
    });

    test('purchaseDate fallback when no service history', () {
      final result = calculator.computeStatus(
        entry: entry(serviceNumber: 1, intervalKm: 3000, intervalDays: 90),
        records: const [],
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 1000,
        now: DateTime(2026, 1, 30),
      );
      expect(result?.kmRemaining, 2000);
      expect(result?.daysRemaining, 61);
      expect(result?.anchor.fromHistory, isFalse);
      expect(result?.anchor.odometerKm, 0);
    });

    test('no history and no purchase date returns null', () {
      final result = calculator.computeStatus(
        entry: entry(serviceNumber: 1, intervalKm: 3000, intervalDays: 90),
        records: const [],
        purchaseDate: null,
        currentOdometerKm: 1000,
        now: DateTime(2026, 1, 30),
      );
      expect(result, isNull);
    });

    test('time anchor follows the latest service date, not purchase', () {
      final result = calculator.computeStatus(
        entry: entry(serviceNumber: 2, intervalKm: null, intervalDays: 180),
        records: [
          record(
              odometerKm: 5000,
              serviceNumber: 1,
              date: DateTime(2026, 3, 15)),
        ],
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 6000,
        now: DateTime(2026, 6, 1),
      );
      // Due Sep 11 (Mar 15 + 180d): 102 days remaining.
      expect(result?.daysRemaining, 102);
      expect(result?.urgency, ReminderUrgency.upToDate);
    });
  });

  group('computeStatus — new-rule one-interval cap', () {
    test('deep km overdue clamps to one interval', () {
      final result = calculator.computeStatus(
        entry: entry(serviceNumber: 1, intervalKm: 500, intervalDays: null),
        records: const [],
        purchaseDate: DateTime(2020, 1, 1),
        currentOdometerKm: 50000,
        now: DateTime(2026, 6, 1),
      );
      expect(result?.kmRemaining, -500);
      expect(result?.urgency, ReminderUrgency.overdue);
    });

    test('deep time overdue clamps to one interval', () {
      final result = calculator.computeStatus(
        entry: entry(serviceNumber: 1, intervalKm: null, intervalDays: 30),
        records: const [],
        purchaseDate: DateTime(2020, 1, 1),
        currentOdometerKm: 0,
        now: DateTime(2026, 6, 1),
      );
      expect(result?.daysRemaining, -30);
      expect(result?.urgency, ReminderUrgency.overdue);
    });

    test('within-interval overdue is untouched by the cap', () {
      final result = calculator.computeStatus(
        entry: entry(serviceNumber: 1, intervalKm: 5000, intervalDays: null),
        records: const [],
        purchaseDate: DateTime(2026, 1, 1),
        currentOdometerKm: 5200,
        now: DateTime(2026, 6, 1),
      );
      expect(result?.kmRemaining, -200);
      expect(result?.urgency, ReminderUrgency.dueSoon);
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

    test('continues past the last stored service with the final interval', () {
      // Schedule continuation: completing stored service 3 derives
      // service 4 from the 3000-to-6000 step (6000 - 3000 = 3000).
      final result = calculator.nextDueEntry(
        rule: rule,
        records: [record(odometerKm: 6000, serviceNumber: 3)],
      );
      expect(result?.serviceNumber, 4);
      expect(result?.intervalKm, 3000);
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

  group('ServiceStatus union', () {
    test('known carries the reminder, unknown carries nothing', () {
      const known = ServiceKnown(null);
      expect(known.reminder, isNull);
      expect(const ServiceUnknown(), isA<ServiceStatus>());
      expect(known, isA<ServiceStatus>());
    });
  });
}
