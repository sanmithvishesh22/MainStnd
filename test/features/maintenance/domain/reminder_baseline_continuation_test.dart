// Initial-odometer baseline + schedule continuation for service reminders.
//
// T-307 D8 (option C): with no qualifying history and a recorded initial
// odometer, configured triggers at or behind the baseline are skipped for
// selection and the first trigger strictly ahead is evaluated at its own
// position. Covers: positional selection (below/equal/between/beyond),
// preservation of configured labels/types/items, history precedence, the
// legacy no-baseline fallback, recurrence continuation past the last
// configured trigger (whole steps, km + days, OR logic), relative-mode
// derivation, irregular intervals, insufficient/invalid schedules (no
// invented reminder), no fake history, neutral derived labels, and
// unchanged stored labels/types. Superseded D6 shift-arithmetic
// expectations were rewritten here when D8 replaced them — not silenced.

import 'package:flutter_test/flutter_test.dart';

import 'package:mainstnd/features/maintenance/domain/models/service_interval_rule.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_record.dart';
import 'package:mainstnd/features/maintenance/domain/reminder_calculator.dart';

ServiceScheduleEntry _entry({
  required int number,
  String? label,
  int? km,
  int? days,
  String? serviceType,
  List<MaintenanceItem> items = const [],
}) {
  return ServiceScheduleEntry(
    serviceNumber: number,
    serviceLabel: label ?? 'Service #$number',
    intervalKm: km,
    intervalDays: days,
    maintenanceItems: items,
    serviceType: serviceType,
  );
}

ServiceIntervalRule _rule(List<ServiceScheduleEntry> schedule) {
  return ServiceIntervalRule(
    vehicleId: 'test_vehicle',
    costTier: 'mid-range',
    serviceSchedule: schedule,
    source: const {'manual': 'test'},
    lastVerified: '2026-01-01',
  );
}

ServiceRecord _rec({
  required String id,
  required int odo,
  int? number,
  DateTime? date,
}) {
  return ServiceRecord(
    id: id,
    serviceType: 'test',
    odometerKm: odo,
    serviceDate: date ?? DateTime(2026, 1, 1),
    serviceNumber: number,
  );
}

/// Four-service schedule: three free + one paid, with explicit
/// serviceType classifications.
ServiceIntervalRule _fourServiceRule() => _rule([
  _entry(number: 1, label: '1st Free Service', km: 1000, days: 30, serviceType: 'free'),
  _entry(number: 2, label: '2nd Free Service', km: 5000, days: 150, serviceType: 'free'),
  _entry(number: 3, label: '3rd Free Service', km: 10000, days: 300, serviceType: 'free'),
  _entry(number: 4, label: '4th Paid Service', km: 15000, days: 450, serviceType: 'paid'),
]);

/// The reported mid-life bike's schedule shape: three free services then
/// two paid, cumulative triggers 500/5000/10000/15000/20000 km and
/// 30/180/300/450/600 days. #4 carries maintenance items so selection can
/// prove they survive untouched.
ServiceIntervalRule _midLifeRule() => _rule([
  _entry(number: 1, label: '1st Free Service', km: 500, days: 30, serviceType: 'free'),
  _entry(number: 2, label: '2nd Free Service', km: 5000, days: 180, serviceType: 'free'),
  _entry(number: 3, label: '3rd Free Service', km: 10000, days: 300, serviceType: 'free'),
  _entry(
    number: 4,
    label: '4th Paid Service',
    km: 15000,
    days: 450,
    serviceType: 'paid',
    items: const [
      MaintenanceItem(
        item: 'Engine oil',
        action: 'replace',
        priority: 'required',
      ),
      MaintenanceItem(
        item: 'Air filter',
        action: 'inspect',
        priority: 'recommended',
      ),
    ],
  ),
  _entry(number: 5, label: '5th Paid Service', km: 20000, days: 600, serviceType: 'paid'),
]);

void main() {
  const calculator = ReminderCalculator();
  final purchaseDate = DateTime(2026, 1, 1);

  group('T-307 D8 baseline trigger selection (no history)', () {
    test('bike added at 0 km keeps configured triggers unchanged', () {
      final result = calculator.computeStatus(
        entry: _entry(number: 1, km: 1000, days: 30),
        records: const [],
        purchaseDate: purchaseDate,
        currentOdometerKm: 200,
        initialOdometerKm: 0,
        now: DateTime(2026, 1, 10),
      );
      expect(result?.anchor.odometerKm, 0);
      expect(result?.anchor.fromHistory, isFalse);
      expect(result?.kmRemaining, 800);
    });

    test('a baseline below the first trigger selects the first service unchanged', () {
      final rule = _midLifeRule();
      final next = calculator.nextDueEntry(
        rule: rule,
        records: const [],
        initialOdometerKm: 300,
      );
      expect(next?.serviceNumber, 1);
      // Exactly the stored object — nothing shifted, nothing re-created.
      expect(identical(next, rule.serviceSchedule.first), isTrue);
      expect(next?.intervalKm, 500);
    });

    test('a baseline between triggers skips behind and picks the next ahead', () {
      final rule = _midLifeRule();
      // 8,000 is behind 500 and 5000; the next trigger strictly ahead is
      // the 10,000 km third service.
      final next = calculator.nextDueEntry(
        rule: rule,
        records: const [],
        initialOdometerKm: 8000,
      );
      expect(next?.serviceNumber, 3);
      expect(identical(next, rule.serviceSchedule[2]), isTrue);
      expect(next?.intervalKm, 10000);

      final result = calculator.computeStatus(
        entry: next!,
        records: const [],
        purchaseDate: purchaseDate,
        currentOdometerKm: 8500,
        initialOdometerKm: 8000,
        now: DateTime(2026, 1, 10),
      );
      // Evaluated at its own position: 10,000 − 8,500, never 8000+10000.
      expect(result?.anchor.odometerKm, 8000);
      expect(result?.anchor.fromHistory, isFalse);
      expect(result?.kmRemaining, 1500);
    });

    test('a baseline equal to a trigger skips it (at-or-behind rule)', () {
      final rule = _midLifeRule();
      final atThird = calculator.nextDueEntry(
        rule: rule,
        records: const [],
        initialOdometerKm: 5000,
      );
      expect(atThird?.serviceNumber, 3);

      final atLast = calculator.nextDueEntry(
        rule: rule,
        records: const [],
        initialOdometerKm: 15000,
      );
      expect(atLast?.serviceNumber, 5);
    });

    test('triggers behind the baseline are skipped for selection, never completed', () {
      final rule = _midLifeRule();
      final next = calculator.nextDueEntry(
        rule: rule,
        records: const [],
        initialOdometerKm: 2000,
      );
      // 500 is behind the 2000 baseline: skipped for selection only.
      expect(next?.serviceNumber, 2);
      // Nothing was mutated or marked done: the stored schedule still
      // starts at service 1, and no records exist.
      expect(rule.serviceSchedule.first.serviceNumber, 1);
      expect(rule.serviceSchedule.first.serviceLabel, '1st Free Service');
      // Without a baseline (legacy/count path) the first service is
      // still next — completion is only ever inferred from records.
      final legacy = calculator.nextDueEntry(rule: rule, records: const []);
      expect(legacy?.serviceNumber, 1);
    });

    test('an entry without a km trigger is never skipped by odometer comparison', () {
      final rule = _rule([
        _entry(number: 1, km: 1000, days: 30),
        _entry(number: 2, days: 60),
        _entry(number: 3, km: 20000, days: 300),
      ]);
      final next = calculator.nextDueEntry(
        rule: rule,
        records: const [],
        initialOdometerKm: 12500,
      );
      // No km position to compare: not skipped, even mid-schedule.
      expect(next?.serviceNumber, 2);
      final result = calculator.computeStatus(
        entry: next!,
        records: const [],
        purchaseDate: DateTime(2026, 7, 19),
        currentOdometerKm: 12500,
        initialOdometerKm: 12500,
        now: DateTime(2026, 10, 17),
      );
      // With no km dimension the day threshold alone decides.
      expect(result?.kmRemaining, isNull);
      expect(result?.daysRemaining, -30);
      expect(result?.triggerReason, TriggerReason.time);
    });

    test('qualifying history wins: the baseline never skips while a record anchors', () {
      final rule = _midLifeRule();
      final records = [
        _rec(id: 's1', odo: 12800, number: 1, date: DateTime(2026, 9, 1)),
      ];
      final next = calculator.nextDueEntry(
        rule: rule,
        records: records,
        initialOdometerKm: 12500,
      );
      // Count-based progression, not positional: #2, not #4.
      expect(next?.serviceNumber, 2);
      final result = calculator.computeStatus(
        entry: next!,
        records: records,
        purchaseDate: purchaseDate,
        currentOdometerKm: 12900,
        initialOdometerKm: 12500,
        now: DateTime(2026, 10, 17),
      );
      // The real record anchors; the baseline is ignored.
      expect(result?.anchor.fromHistory, isTrue);
      expect(result?.anchor.odometerKm, 12800);
      expect(result?.kmRemaining, (12800 + 5000) - 12900);
    });

    test('beyond every configured trigger, the recurrence continues ahead of the baseline', () {
      final rule = _midLifeRule();
      final next = calculator.nextDueEntry(
        rule: rule,
        records: const [],
        initialOdometerKm: 22000,
      );
      // Final configured pair: 15000→20000 km (step 5000), 450→600 days
      // (step 150). First continuation position: 25,000 km / day 750.
      expect(next?.serviceNumber, 6);
      expect(next?.intervalKm, 25000);
      expect(next?.intervalDays, 750);
      expect(next?.serviceLabel, 'Service 6');
      expect(next?.serviceType, 'paid');
      expect(next?.maintenanceItems, isEmpty);

      final result = calculator.computeStatus(
        entry: next!,
        records: const [],
        purchaseDate: DateTime(2026, 7, 19),
        currentOdometerKm: 22000,
        initialOdometerKm: 22000,
        now: DateTime(2026, 10, 17),
      );
      expect(result?.kmRemaining, 3000);
      expect(result?.daysRemaining, 750 - 90);
      expect(result?.urgency, ReminderUrgency.upToDate);
    });

    test('whole steps advance until the continuation clears the baseline', () {
      final rule = _midLifeRule();
      // The first continuation (25,000) is also behind a 26,000
      // baseline; the second (30,000 km / day 900) is the one ahead.
      final next = calculator.nextDueEntry(
        rule: rule,
        records: const [],
        initialOdometerKm: 26000,
      );
      expect(next?.serviceNumber, 7);
      expect(next?.intervalKm, 30000);
      expect(next?.intervalDays, 900);
      expect(next?.serviceType, 'paid');
    });

    test('no derivable interval means no reminder is fabricated', () {
      // Single-entry schedule: every configured trigger is behind the
      // baseline and no recurrence can be derived.
      final single = _rule([
        _entry(number: 1, km: 500, days: 30, serviceType: 'free'),
      ]);
      expect(
        calculator.nextDueEntry(
          rule: single,
          records: const [],
          initialOdometerKm: 12500,
        ),
        isNull,
      );

      // Equal final pairs: neither dimension yields an interval.
      final equal = _rule([
        _entry(number: 1, km: 5000, days: 150),
        _entry(number: 2, km: 5000, days: 150),
      ]);
      expect(
        calculator.nextDueEntry(
          rule: equal,
          records: const [],
          initialOdometerKm: 6000,
        ),
        isNull,
      );

      // Empty schedule stays null with or without a baseline.
      expect(
        calculator.nextDueEntry(
          rule: _rule(const []),
          records: const [],
          initialOdometerKm: 12500,
        ),
        isNull,
      );
    });

    test('a continuation keeps its valid dimension while an invalid one stays null', () {
      final rule = _rule([
        _entry(number: 1, km: 3000, days: 150),
        // Equal km triggers (invalid) but stepping day triggers.
        _entry(number: 2, km: 3000, days: 300),
      ]);
      // Both km triggers (3000) are behind a 5,000 baseline, so the km
      // dimension cannot continue; the day pair can.
      final next = calculator.nextDueEntry(
        rule: rule,
        records: const [],
        initialOdometerKm: 5000,
      );
      expect(next?.serviceNumber, 3);
      expect(next?.intervalKm, isNull);
      expect(next?.intervalDays, 450);
      expect(next?.serviceType, 'paid');
    });

    test('omitted baseline falls back to the legacy 0-km anchor', () {
      final result = calculator.computeStatus(
        entry: _entry(number: 1, km: 1000, days: 3650),
        records: const [],
        purchaseDate: purchaseDate,
        currentOdometerKm: 200,
        now: DateTime(2026, 1, 10),
      );
      expect(result?.anchor.odometerKm, 0);
      expect(result?.kmRemaining, 800);
    });

    // Regression group for the reported dashboard case: a bike whose
    // odometer was already 12,500 km when it was added, no qualifying
    // service history. Under T-307 D8 the 500/5000/10000 triggers sit
    // behind the bike, and the next applicable service is the 15,000 km
    // fourth service — evaluated at its own position and its own date
    // window, never shifted and never overdue from an earlier window.
    group('reported mid-life bike case (12,500 km baseline)', () {
      final viewedOn = DateTime(2026, 10, 17);
      final purchase90DaysBack = DateTime(2026, 7, 19);

      test('selection picks the 15,000 km trigger with its label/type/items intact', () {
        final rule = _midLifeRule();
        final next = calculator.nextDueEntry(
          rule: rule,
          records: const [],
          initialOdometerKm: 12500,
        );
        expect(next?.serviceNumber, 4);
        // Exactly the stored object: no mutation, no shift, no re-creation.
        expect(identical(next, rule.serviceSchedule[3]), isTrue);
        expect(next?.serviceLabel, '4th Paid Service');
        expect(next?.serviceType, 'paid');
        expect(next?.maintenanceItems, hasLength(2));
        expect(next?.intervalKm, 15000);
        expect(next?.intervalDays, 450);
      });

      test('evaluation at 12,500 km / 90-day-old purchase: 2,500 km left, not overdue', () {
        final rule = _midLifeRule();
        final next = calculator.nextDueEntry(
          rule: rule,
          records: const [],
          initialOdometerKm: 12500,
        )!;
        final result = calculator.computeStatus(
          entry: next,
          records: const [],
          // The reported shape: the 1st service's 30-day window elapsed
          // 60 days ago — which must not matter for the 4th service.
          purchaseDate: purchase90DaysBack,
          currentOdometerKm: 12500,
          initialOdometerKm: 12500,
          now: viewedOn,
        );
        expect(result?.anchor.odometerKm, 12500);
        expect(result?.anchor.fromHistory, isFalse);
        expect(result?.anchor.date, purchase90DaysBack);
        // Distance at the trigger's own position: 15,000 − 12,500.
        expect(result?.kmRemaining, 2500);
        // Date on its own 450-day window, 360 days out — not the
        // 30/180-day windows of the services behind it.
        expect(result?.daysRemaining, 360);
        expect(result?.urgency, ReminderUrgency.upToDate);
        expect(result?.triggerReason, TriggerReason.none);
      });

      test('its own date trigger still fires it: 500-day-old purchase is overdue by time', () {
        final rule = _midLifeRule();
        final next = calculator.nextDueEntry(
          rule: rule,
          records: const [],
          initialOdometerKm: 12500,
        )!;
        final result = calculator.computeStatus(
          entry: next,
          records: const [],
          // #4's own 450-day window elapsed 50 days ago (so did the
          // earlier windows — the verdict is its own either way).
          purchaseDate: DateTime(2025, 6, 4),
          currentOdometerKm: 12500,
          initialOdometerKm: 12500,
          now: viewedOn,
        );
        expect(result?.kmRemaining, 2500);
        expect(result?.daysRemaining, -50);
        expect(result?.triggerReason, TriggerReason.time);
        expect(result?.urgency, ReminderUrgency.overdue);
      });

      test('its own distance trigger fires it: due at 15,000, overdue past the buffer', () {
        final rule = _midLifeRule();
        final next = calculator.nextDueEntry(
          rule: rule,
          records: const [],
          initialOdometerKm: 12500,
        )!;
        final freshPurchase = DateTime(2026, 10, 7);

        final atTrigger = calculator.computeStatus(
          entry: next,
          records: const [],
          purchaseDate: freshPurchase,
          currentOdometerKm: 15000,
          initialOdometerKm: 12500,
          now: viewedOn,
        );
        expect(atTrigger?.kmRemaining, 0);
        expect(atTrigger?.triggerReason, TriggerReason.mileage);
        expect(atTrigger?.urgency, ReminderUrgency.dueSoon);

        final pastBuffer = calculator.computeStatus(
          entry: next,
          records: const [],
          purchaseDate: freshPurchase,
          currentOdometerKm: 16000,
          initialOdometerKm: 12500,
          now: viewedOn,
        );
        expect(pastBuffer?.kmRemaining, -1000);
        expect(pastBuffer?.triggerReason, TriggerReason.mileage);
        expect(pastBuffer?.urgency, ReminderUrgency.overdue);
      });

      test('a legacy 12,500 km bike without the field keeps the pre-baseline result', () {
        // No initial odometer (field predates the bike): the legacy
        // path, unchanged by D8 — 0 + 500 − 12,500, clamped to one
        // interval.
        final result = calculator.computeStatus(
          entry: _entry(number: 1, km: 500, days: 30),
          records: const [],
          purchaseDate: DateTime(2026, 10, 7),
          currentOdometerKm: 12500,
          now: viewedOn,
        );
        expect(result?.anchor.odometerKm, 0);
        expect(result?.anchor.fromHistory, isFalse);
        expect(result?.kmRemaining, -500);
        expect(result?.urgency, ReminderUrgency.overdue);
      });
    });

    // Follow-up pass (T-307 D8 day-trigger verification): on the baseline
    // path, the date side of the reminder is the SELECTED service's own
    // configured day threshold applied to the purchase-date anchor —
    // never the first service's window, and never a re-derived value.
    // These cases pin the reported mid-life shape at fixed ages so the
    // "which day window" question cannot hide behind DateTime.now().
    group("day-trigger selection: the selected service's own window", () {
      final viewedOn = DateTime(2026, 10, 17);

      ServiceReminder reminderAtAge(int ageDays, {int currentOdo = 12500}) {
        final rule = _midLifeRule();
        final next = calculator.nextDueEntry(
          rule: rule,
          records: const [],
          initialOdometerKm: 12500,
        )!;
        return calculator.computeStatus(
          entry: next,
          records: const [],
          purchaseDate: viewedOn.subtract(Duration(days: ageDays)),
          currentOdometerKm: currentOdo,
          initialOdometerKm: 12500,
          now: viewedOn,
        )!;
      }

      test('earlier windows all elapsed, own window ahead: not overdue (age 336)', () {
        final result = reminderAtAge(336);
        // The 30/180/300-day windows of services 1-3 elapsed 306/156/36
        // days ago. The selected 4th service carries its own 450-day
        // window: 114 days out, so nothing fires.
        expect(result.daysRemaining, 114);
        expect(result.kmRemaining, 2500);
        expect(
          result.anchor.date,
          viewedOn.subtract(const Duration(days: 336)),
        );
        expect(result.anchor.fromHistory, isFalse);
        expect(result.urgency, ReminderUrgency.upToDate);
        expect(result.triggerReason, TriggerReason.none);
      });

      test('own window inside the due-soon lead: due soon by its own threshold (age 445)', () {
        final result = reminderAtAge(445);
        expect(result.daysRemaining, 5);
        expect(result.urgency, ReminderUrgency.dueSoon);
        // Inside the lead window, not fired yet.
        expect(result.triggerReason, TriggerReason.none);
      });

      test('own trigger just fired stays due soon inside the overdue buffer (age 460)', () {
        final result = reminderAtAge(460);
        expect(result.daysRemaining, -10);
        expect(result.urgency, ReminderUrgency.dueSoon);
        expect(result.triggerReason, TriggerReason.time);
      });
    });

    group('day-trigger selection: recurrence and unusable day pairs', () {
      final viewedOn = DateTime(2026, 10, 17);

      test('the seeded KTM shape continues km and days together past 12,500', () {
        // Literal seed shape (firestore-seed/seed-data/serviceIntervalRules.json):
        // 500 km / 30 days then 5000 km / 180 days, no serviceType field.
        final rule = _rule([
          _entry(number: 1, label: '1st Free Service', km: 500, days: 30),
          _entry(number: 2, label: '2nd Service', km: 5000, days: 180),
        ]);
        final next = calculator.nextDueEntry(
          rule: rule,
          records: const [],
          initialOdometerKm: 12500,
        );
        // Steps: 4500 km / 150 days. k=2 clears the 12,500 baseline
        // (9,500 is behind it, 14,000 is ahead), so the occurrence
        // carries km 14,000 and day 180 + 2*150 = 480 — the same
        // number of whole steps on both dimensions.
        expect(next?.serviceNumber, 4);
        expect(next?.intervalKm, 14000);
        expect(next?.intervalDays, 480);
        expect(next?.serviceLabel, 'Service 4');
        expect(next?.serviceType, 'paid');

        final result = calculator.computeStatus(
          entry: next!,
          records: const [],
          purchaseDate: viewedOn.subtract(const Duration(days: 90)),
          currentOdometerKm: 12500,
          initialOdometerKm: 12500,
          now: viewedOn,
        );
        expect(result?.kmRemaining, 1500);
        expect(result?.daysRemaining, 390);
        expect(result?.urgency, ReminderUrgency.upToDate);
        // The configured schedule is untouched by the derivation.
        expect(rule.serviceSchedule, hasLength(2));
        expect(rule.serviceSchedule.last.intervalKm, 5000);
        expect(rule.serviceSchedule.last.intervalDays, 180);
      });

      test('unusable final day pairs never fabricate a day trigger', () {
        final variants = <String, List<ServiceScheduleEntry>>{
          'equal days': [
            _entry(number: 1, km: 500, days: 30),
            _entry(number: 2, km: 5000, days: 180),
            _entry(number: 3, km: 10000, days: 180),
          ],
          'stepping-back days': [
            _entry(number: 1, km: 500, days: 30),
            _entry(number: 2, km: 5000, days: 180),
            _entry(number: 3, km: 10000, days: 120),
          ],
          'non-positive days': [
            _entry(number: 1, km: 500, days: 30),
            _entry(number: 2, km: 5000, days: 180),
            _entry(number: 3, km: 10000, days: 0),
          ],
        };
        for (final variant in variants.entries) {
          // All km triggers sit at or behind the baseline; the final
          // km pair (5000 -> 10000) continues, the final day pair cannot.
          final next = calculator.nextDueEntry(
            rule: _rule(variant.value),
            records: const [],
            initialOdometerKm: 12500,
          );
          expect(next?.serviceNumber, 4, reason: variant.key);
          expect(next?.intervalKm, 15000, reason: variant.key);
          // No fabricated day position from an unusable pair.
          expect(next?.intervalDays, isNull, reason: variant.key);

          final result = calculator.computeStatus(
            entry: next!,
            records: const [],
            purchaseDate: viewedOn.subtract(const Duration(days: 90)),
            currentOdometerKm: 12500,
            initialOdometerKm: 12500,
            now: viewedOn,
          );
          expect(result?.daysRemaining, isNull, reason: variant.key);
          expect(result?.kmRemaining, 2500, reason: variant.key);
        }
      });

      test('a configured entry keeps its stored day threshold even when out of order', () {
        // Service 3's configured day threshold (120) sits behind
        // service 2's (180). Configured data is used exactly as stored:
        // selection is positional on km, and nothing silently re-derives
        // or reorders the brand's thresholds.
        final rule = _rule([
          _entry(number: 1, km: 500, days: 30),
          _entry(number: 2, km: 5000, days: 180),
          _entry(number: 3, km: 15000, days: 120),
        ]);
        final next = calculator.nextDueEntry(
          rule: rule,
          records: const [],
          initialOdometerKm: 12500,
        );
        expect(next?.serviceNumber, 3);
        expect(identical(next, rule.serviceSchedule[2]), isTrue);
        expect(next?.intervalDays, 120);

        final result = calculator.computeStatus(
          entry: next!,
          records: const [],
          purchaseDate: viewedOn.subtract(const Duration(days: 90)),
          currentOdometerKm: 12500,
          initialOdometerKm: 12500,
          now: viewedOn,
        );
        expect(result?.daysRemaining, 30);
        expect(result?.kmRemaining, 2500);
      });
    });
  });

  group('schedule continuation', () {
    test('after service 4, the 5th uses the 3-to-4 interval', () {
      final rule = _fourServiceRule();
      final records = [
        _rec(id: 's1', odo: 1000, number: 1, date: DateTime(2026, 2, 1)),
        _rec(id: 's2', odo: 5000, number: 2, date: DateTime(2026, 6, 1)),
        _rec(id: 's3', odo: 10000, number: 3, date: DateTime(2026, 10, 1)),
        _rec(id: 's4', odo: 15000, number: 4, date: DateTime(2027, 2, 1)),
      ];
      final next = calculator.nextDueEntry(rule: rule, records: records);
      expect(next?.serviceNumber, 5);
      // Final differences: 15000-10000 km, 450-300 days.
      expect(next?.intervalKm, 5000);
      expect(next?.intervalDays, 150);
    });

    test('6th and later occurrences keep the same derived interval', () {
      final rule = _fourServiceRule();
      final records = [
        _rec(id: 's1', odo: 1000, number: 1, date: DateTime(2026, 2, 1)),
        _rec(id: 's2', odo: 5000, number: 2, date: DateTime(2026, 6, 1)),
        _rec(id: 's3', odo: 10000, number: 3, date: DateTime(2026, 10, 1)),
        _rec(id: 's4', odo: 15000, number: 4, date: DateTime(2027, 2, 1)),
        _rec(id: 's5', odo: 20000, number: 5, date: DateTime(2027, 7, 1)),
      ];
      final sixth = calculator.nextDueEntry(rule: rule, records: records);
      expect(sixth?.serviceNumber, 6);
      expect(sixth?.intervalKm, 5000);
      expect(sixth?.intervalDays, 150);

      final seventh = calculator.nextDueEntry(
        rule: rule,
        records: [...records, _rec(id: 's6', odo: 25000, number: 6)],
      );
      expect(seventh?.serviceNumber, 7);
      expect(seventh?.intervalKm, 5000);
    });

    test('day continuation uses the last two configured day triggers', () {
      final anchorDate = DateTime(2027, 2, 1);
      final result = calculator.computeStatus(
        entry: _entry(number: 5, km: 5000, days: 150),
        records: [
          _rec(id: 's4', odo: 15000, number: 4, date: anchorDate),
        ],
        purchaseDate: purchaseDate,
        currentOdometerKm: 15500,
        now: anchorDate.add(const Duration(days: 140)),
      );
      expect(result?.daysRemaining, 10);
      expect(result?.kmRemaining, 4500);
      // Km is 4500 away (up-to-date on its own); the derived 150-day
      // trigger alone pulls urgency into due-soon via the OR rule.
      expect(result?.urgency, ReminderUrgency.dueSoon);
      expect(result?.triggerReason, TriggerReason.none);
    });

    test('km and day thresholds independently cause due-soon (OR rule)', () {
      final anchorDate = DateTime(2027, 2, 1);
      final byKm = calculator.computeStatus(
        entry: _entry(number: 5, km: 5000, days: 150),
        records: [_rec(id: 's4', odo: 15000, number: 4, date: anchorDate)],
        purchaseDate: purchaseDate,
        // 400 km to the derived trigger, 100+ days away: km fires alone.
        currentOdometerKm: 15000 + 5000 - 400,
        now: anchorDate.add(const Duration(days: 10)),
      );
      expect(byKm?.urgency, ReminderUrgency.dueSoon);

      final byDays = calculator.computeStatus(
        entry: _entry(number: 5, km: 5000, days: 150),
        records: [_rec(id: 's4', odo: 15000, number: 4, date: anchorDate)],
        purchaseDate: purchaseDate,
        // Km far away, 10 days away: time fires alone.
        currentOdometerKm: 15500,
        now: anchorDate.add(const Duration(days: 140)),
      );
      expect(byDays?.urgency, ReminderUrgency.dueSoon);
    });

    test('irregular intervals use the actual final difference', () {
      final rule = _rule([
        _entry(number: 1, km: 1000, days: 30),
        _entry(number: 2, km: 6000, days: 180),
        _entry(number: 3, km: 10000, days: 300),
      ]);
      final next = calculator.nextDueEntry(
        rule: rule,
        records: [
          _rec(id: 's1', odo: 1, number: 1),
          _rec(id: 's2', odo: 2, number: 2),
          _rec(id: 's3', odo: 3, number: 3),
        ],
      );
      // Final differences (4000 km, 120 days), not an earlier step.
      expect(next?.serviceNumber, 4);
      expect(next?.intervalKm, 4000);
      expect(next?.intervalDays, 120);
    });

    test('relative-increment data uses the last configured increment', () {
      final schedule = [
        _entry(number: 1, km: 1000, days: 30),
        _entry(number: 2, km: 4000, days: 120),
      ];
      final recurring = calculator.recurringTriggerInterval(
        schedule: schedule,
        cumulative: false,
      );
      expect(recurring?.km, 4000);
      expect(recurring?.days, 120);
    });

    test('one-entry schedule derives nothing', () {
      final rule = _rule([_entry(number: 1, km: 1000, days: 30)]);
      final next = calculator.nextDueEntry(
        rule: rule,
        records: [_rec(id: 's1', odo: 1000, number: 1)],
      );
      expect(next, isNull);
      expect(
        calculator.recurringTriggerInterval(schedule: rule.serviceSchedule),
        isNull,
      );
    });

    test('equal final triggers derive nothing', () {
      final rule = _rule([
        _entry(number: 1, km: 5000, days: 150),
        _entry(number: 2, km: 5000, days: 150),
      ]);
      final next = calculator.nextDueEntry(
        rule: rule,
        records: [
          _rec(id: 's1', odo: 1, number: 1),
          _rec(id: 's2', odo: 2, number: 2),
        ],
      );
      expect(next, isNull);
    });

    test('non-monotonic final triggers derive nothing', () {
      final rule = _rule([
        _entry(number: 1, km: 10000, days: 300),
        _entry(number: 2, km: 5000, days: 150),
      ]);
      final next = calculator.nextDueEntry(
        rule: rule,
        records: [
          _rec(id: 's1', odo: 1, number: 1),
          _rec(id: 's2', odo: 2, number: 2),
        ],
      );
      expect(next, isNull);
    });

    test('a valid dimension continues while an invalid one stays null', () {
      final rule = _rule([
        _entry(number: 1, km: 5000, days: 150),
        // Equal km triggers (invalid) but stepping day triggers.
        _entry(number: 2, km: 5000, days: 300),
      ]);
      final next = calculator.nextDueEntry(
        rule: rule,
        records: [
          _rec(id: 's1', odo: 1, number: 1),
          _rec(id: 's2', odo: 2, number: 2),
        ],
      );
      expect(next?.serviceNumber, 3);
      expect(next?.intervalKm, isNull);
      expect(next?.intervalDays, 150);
    });

    test('fully missing final triggers derive nothing', () {
      final rule = _rule([
        _entry(number: 1),
        _entry(number: 2),
      ]);
      final next = calculator.nextDueEntry(
        rule: rule,
        records: [
          _rec(id: 's1', odo: 1, number: 1),
          _rec(id: 's2', odo: 2, number: 2),
        ],
      );
      expect(next, isNull);
    });

    test('derived occurrences create no history and complete explicitly', () {
      final rule = _fourServiceRule();
      final records = [
        _rec(id: 's1', odo: 1000, number: 1, date: DateTime(2026, 2, 1)),
        _rec(id: 's2', odo: 5000, number: 2, date: DateTime(2026, 6, 1)),
        _rec(id: 's3', odo: 10000, number: 3, date: DateTime(2026, 10, 1)),
        _rec(id: 's4', odo: 15000, number: 4, date: DateTime(2027, 2, 1)),
      ];
      final next = calculator.nextDueEntry(rule: rule, records: records);
      expect(next?.serviceNumber, 5);
      // Still only four real records: nothing was fabricated.
      expect(records.where((r) => r.serviceNumber == 5), isEmpty);
      // Completing service 5 takes an explicit record with that number.
      final after = calculator.nextDueEntry(
        rule: rule,
        records: [
          ...records,
          _rec(id: 's5', odo: 20000, number: 5, date: DateTime(2027, 7, 1)),
        ],
      );
      expect(after?.serviceNumber, 6);
    });

    test('stored labels are unchanged; derived labels stay neutral', () {
      final rule = _fourServiceRule();
      expect(
        rule.serviceSchedule.map((e) => e.serviceLabel).toList(),
        [
          '1st Free Service',
          '2nd Free Service',
          '3rd Free Service',
          '4th Paid Service',
        ],
      );
      final next = calculator.nextDueEntry(
        rule: rule,
        records: [
          _rec(id: 's1', odo: 1, number: 1),
          _rec(id: 's2', odo: 2, number: 2),
          _rec(id: 's3', odo: 3, number: 3),
          _rec(id: 's4', odo: 4, number: 4),
        ],
      );
      expect(next?.serviceLabel, isNot(contains('Free')));
      expect(next?.serviceLabel, isNot(contains('Paid')));
      expect(next?.maintenanceItems, isEmpty);
    });

    /// Classification decision (T-307 D7): every extrapolated occurrence
    /// beyond the configured schedule is classified **paid** — a continuation
    /// past the explicitly configured free-service schedule. The model now
    /// carries `serviceType`, so derived entries are explicitly `paid` while
    /// keeping the neutral `Service N` label and empty maintenance items.
    /// They are reminder-only and never become service-history records.
    test('derived occurrences are explicitly classified as paid', () {
      final rule = _fourServiceRule();
      final derived = calculator.nextDueEntry(
        rule: rule,
        records: [
          _rec(id: 's1', odo: 1, number: 1),
          _rec(id: 's2', odo: 2, number: 2),
          _rec(id: 's3', odo: 3, number: 3),
          _rec(id: 's4', odo: 4, number: 4),
        ],
      );
      // Paid intent: beyond the last configured (paid) service.
      expect(derived?.serviceNumber, 5);
      // Neutral label — never claims free or paid.
      expect(derived?.serviceLabel, 'Service 5');
      expect(derived?.serviceLabel, isNot(contains('Free')));
      expect(derived?.serviceLabel, isNot(contains('Paid')));
      // No invented work scope.
      expect(derived?.maintenanceItems, isEmpty);
      // Explicit paid classification for the extrapolated occurrence.
      expect(derived?.serviceType, 'paid');
    });

    test('configured entries are not mutated by recurrence generation', () {
      final rule = _fourServiceRule();
      final before = <int, String?>{};
      for (final e in rule.serviceSchedule) {
        before[e.serviceNumber] = e.serviceType;
      }
      // Run recurrence generation repeatedly; it must not alter stored entries.
      calculator.nextDueEntry(
        rule: rule,
        records: [
          _rec(id: 's1', odo: 1, number: 1),
          _rec(id: 's2', odo: 2, number: 2),
          _rec(id: 's3', odo: 3, number: 3),
          _rec(id: 's4', odo: 4, number: 4),
        ],
      );
      calculator.nextDueEntry(
        rule: rule,
        records: [
          _rec(id: 's1', odo: 1, number: 1),
          _rec(id: 's2', odo: 2, number: 2),
          _rec(id: 's3', odo: 3, number: 3),
          _rec(id: 's4', odo: 4, number: 4),
          _rec(id: 's5', odo: 5, number: 5),
        ],
      );
      for (final e in rule.serviceSchedule) {
        expect(e.serviceType, before[e.serviceNumber]);
      }
      // Stored classifications are exactly as configured.
      expect(rule.serviceSchedule.first.serviceType, 'free');
      expect(rule.serviceSchedule.last.serviceType, 'paid');
    });

    test('extrapolated entries stay paid across consecutive recurrences', () {
      final rule = _fourServiceRule();
      final records = [
        _rec(id: 's1', odo: 1, number: 1),
        _rec(id: 's2', odo: 2, number: 2),
        _rec(id: 's3', odo: 3, number: 3),
        _rec(id: 's4', odo: 4, number: 4),
      ];
      final fifth = calculator.nextDueEntry(rule: rule, records: records);
      expect(fifth?.serviceType, 'paid');

      final sixth = calculator.nextDueEntry(
        rule: rule,
        records: [...records, _rec(id: 's5', odo: 5, number: 5)],
      );
      expect(sixth?.serviceType, 'paid');

      final seventh = calculator.nextDueEntry(
        rule: rule,
        records: [
          ...records,
          _rec(id: 's5', odo: 5, number: 5),
          _rec(id: 's6', odo: 6, number: 6),
        ],
      );
      expect(seventh?.serviceType, 'paid');
    });

    test('derived overdue magnitude keeps the one-interval cap', () {
      final result = calculator.computeStatus(
        entry: _entry(number: 5, km: 5000, days: null),
        records: [_rec(id: 's4', odo: 15000, number: 4)],
        purchaseDate: purchaseDate,
        // 9000 past the derived trigger: clamped to one interval.
        currentOdometerKm: 15000 + 5000 + 9000,
        now: DateTime(2026, 1, 10),
      );
      expect(result?.kmRemaining, -5000);
      expect(result?.urgency, ReminderUrgency.overdue);
    });

    test('gaps inside the schedule still return null', () {
      final rule = _rule([
        _entry(number: 1, km: 1000, days: 30),
        _entry(number: 3, km: 10000, days: 300),
      ]);
      final next = calculator.nextDueEntry(
        rule: rule,
        records: [_rec(id: 's1', odo: 1000, number: 1)],
      );
      expect(next, isNull);
    });

    test('empty schedule still returns null', () {
      final next = calculator.nextDueEntry(
        rule: _rule(const []),
        records: const [],
      );
      expect(next, isNull);
    });
  });

  // Reported dashboard card (17 October 2026): the live "Next Service"
  // card for a bike added mid-life at 12,500 km read
  // "4th_paid_service • overdue / 2500 km left • -540 days left". The
  // bike carries the production `bajaj_pulsar_n250` schedule
  // (500/30 free, 5000/240 free, 10000/360 free, 15000/540 paid — the
  // rule copy synced on the device) and, per the bike's own Service
  // tab, a purchase date of 2023-07-22. This group pins the arithmetic
  // behind exactly that card: positional selection to the paid 4th
  // service; "2500 km left" as 15000 − 12500 at base 0 (D8); and
  // "-540 days" as the T-307 D4 one-interval cap over the raw
  // 540 − 1183 = -643 — not a stray threshold, not a double-applied
  // baseline, and not the purchase anchor being replaced by the
  // bike-add date.
  group('reported Pulsar N250 card: mid-life 12500 km, purchased 2023-07-22', () {
    ServiceIntervalRule n250Rule() => _rule([
      _entry(
        number: 1,
        label: '1st_free_service',
        km: 500,
        days: 30,
        serviceType: 'free',
      ),
      _entry(
        number: 2,
        label: '2nd_free_service',
        km: 5000,
        days: 240,
        serviceType: 'free',
      ),
      _entry(
        number: 3,
        label: '3rd_free_service',
        km: 10000,
        days: 360,
        serviceType: 'free',
      ),
      _entry(
        number: 4,
        label: '4th_paid_service',
        km: 15000,
        days: 540,
        serviceType: 'paid',
      ),
    ]);

    final reportedPurchaseDate = DateTime(2023, 7, 22);
    final reportedViewedOn = DateTime(2026, 10, 17);

    test('selects the configured paid 4th service at its own position', () {
      final rule = n250Rule();
      final next = calculator.nextDueEntry(
        rule: rule,
        records: const [],
        initialOdometerKm: 12500,
      );
      // 500 / 5000 / 10000 sit at or behind the baseline; 15000 is the
      // first strictly-ahead trigger, kept exactly as stored.
      expect(next?.serviceNumber, 4);
      expect(identical(next, rule.serviceSchedule[3]), isTrue);
      expect(next?.serviceLabel, '4th_paid_service');
      expect(next?.serviceType, 'paid');
      expect(next?.intervalKm, 15000);
      expect(next?.intervalDays, 540);
    });

    test('-540 days is the cap over a 643-day time overdue from the stored purchase date', () {
      final entry = n250Rule().serviceSchedule[3];
      final result = calculator.computeStatus(
        entry: entry,
        records: const [],
        purchaseDate: reportedPurchaseDate,
        currentOdometerKm: 12500,
        initialOdometerKm: 12500,
        now: reportedViewedOn,
      )!;

      // Calculate the expectation from the actual fixture rather than
      // restating the display: the selected entry's own 540 days from
      // purchase 2023-07-22, then the D4 one-interval floor.
      final ageDays = reportedViewedOn.difference(reportedPurchaseDate).inDays;
      expect(ageDays, 1183);
      final raw = entry.intervalDays! - ageDays;
      expect(raw, -643);
      final expected = raw < -entry.intervalDays! ? -entry.intervalDays! : raw;
      expect(expected, -540);

      expect(identical(result.scheduleEntry, entry), isTrue);
      expect(result.daysRemaining, expected);
      expect(result.daysRemaining, -540);
      // The cap engaged: the true overdue is 643 days, deeper than shown.
      expect(result.daysRemaining, greaterThan(raw));
      expect(result.kmRemaining, 2500);
      expect(result.urgency, ReminderUrgency.overdue);
      expect(result.triggerReason, TriggerReason.time);
      expect(result.anchor.fromHistory, isFalse);
      expect(result.anchor.date, reportedPurchaseDate);
    });

    test('with a later purchase date the same entry reads unclamped', () {
      final entry = n250Rule().serviceSchedule[3];
      final laterPurchase =
          reportedViewedOn.subtract(const Duration(days: 817));
      final result = calculator.computeStatus(
        entry: entry,
        records: const [],
        purchaseDate: laterPurchase,
        currentOdometerKm: 12500,
        initialOdometerKm: 12500,
        now: reportedViewedOn,
      )!;
      // 540 − 817 = -277: past due, inside the cap, passes through whole.
      expect(result.daysRemaining, -277);
      expect(result.kmRemaining, 2500);
      expect(result.triggerReason, TriggerReason.time);
    });
  });
}
