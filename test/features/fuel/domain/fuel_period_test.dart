// Rolling-period filtering for the bike detail Fuel tab.
//
// The cutoffs are calendar arithmetic anchored to a fixed instant, never
// a day count, so every case here is deterministic: `now` is injected,
// never the wall clock.

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/fuel/domain/fuel_period.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';

FillUp _at(
  String id,
  DateTime timestamp, {
  double litres = 5,
  int odometerKm = 1000,
  num? costInr,
}) => FillUp(
  id: id,
  timestamp: timestamp,
  litres: litres,
  odometerKm: odometerKm,
  isFullTank: true,
  costInr: costInr,
);

void main() {
  group('calendar month subtraction', () {
    test('31 March minus one month is the last valid day of February', () {
      final cutoff = subtractCalendarMonths(DateTime(2026, 3, 31, 9, 30), 1);

      expect(cutoff, DateTime(2026, 2, 28, 9, 30));
    });

    test('31 March minus one month is 29 February in a leap year', () {
      final cutoff = subtractCalendarMonths(DateTime(2028, 3, 31, 9, 30), 1);

      expect(cutoff, DateTime(2028, 2, 29, 9, 30));
    });

    test('subtracting months across a year boundary keeps the year right', () {
      expect(
        subtractCalendarMonths(DateTime(2026, 1, 15, 8), 1),
        DateTime(2025, 12, 15, 8),
      );
      expect(
        subtractCalendarMonths(DateTime(2026, 3, 15, 8), 3),
        DateTime(2025, 12, 15, 8),
      );
      expect(
        subtractCalendarMonths(DateTime(2026, 10, 15, 8), 6),
        DateTime(2026, 4, 15, 8),
      );
    });

    test('the time of day survives the subtraction', () {
      final cutoff = subtractCalendarMonths(
        DateTime(2026, 10, 19, 14, 35, 12, 400, 500),
        1,
      );

      expect(cutoff.hour, 14);
      expect(cutoff.minute, 35);
      expect(cutoff.second, 12);
      expect(cutoff.millisecond, 400);
      expect(cutoff.microsecond, 500);
    });

    test('a month with 30 days clamps 31 March backwards correctly', () {
      // 31 May minus one month: April has 30 days.
      expect(
        subtractCalendarMonths(DateTime(2026, 5, 31, 12), 1),
        DateTime(2026, 4, 30, 12),
      );
    });
  });

  group('calendar year subtraction', () {
    test('29 February minus one year clamps to 28 February', () {
      final cutoff = subtractCalendarYears(DateTime(2028, 2, 29, 10), 1);

      expect(cutoff, DateTime(2027, 2, 28, 10));
    });

    test('a leap day minus four years lands on a leap day', () {
      final cutoff = subtractCalendarYears(DateTime(2028, 2, 29, 10), 4);

      expect(cutoff, DateTime(2024, 2, 29, 10));
    });

    test('the time of day survives the subtraction', () {
      final cutoff = subtractCalendarYears(DateTime(2026, 10, 19, 7, 5), 1);

      expect(cutoff, DateTime(2025, 10, 19, 7, 5));
    });
  });

  group('cutoffs per period', () {
    final now = DateTime(2026, 10, 19, 14, 30);

    test('each period anchors on its own calendar distance', () {
      expect(fuelPeriodCutoff(FuelPeriod.oneMonth, now), DateTime(2026, 9, 19, 14, 30));
      expect(fuelPeriodCutoff(FuelPeriod.threeMonths, now), DateTime(2026, 7, 19, 14, 30));
      expect(fuelPeriodCutoff(FuelPeriod.sixMonths, now), DateTime(2026, 4, 19, 14, 30));
      expect(fuelPeriodCutoff(FuelPeriod.oneYear, now), DateTime(2025, 10, 19, 14, 30));
      expect(fuelPeriodCutoff(FuelPeriod.allTime, now), isNull);
    });
  });

  group('fillUpsInPeriod', () {
    final now = DateTime(2026, 10, 19, 14, 30);

    test('the cutoff instant itself is inside the window', () {
      final visible = fillUpsInPeriod(
        [
          _at('onCutoff', DateTime(2026, 9, 19, 14, 30)),
          _at('before', DateTime(2026, 9, 19, 14, 29, 59, 999)),
        ],
        FuelPeriod.oneMonth,
        now: now,
      );

      expect(visible.map((f) => f.id).toList(), ['onCutoff']);
    });

    test('a future-dated record is outside every limited period', () {
      for (final period in FuelPeriod.values.where(
        (p) => p != FuelPeriod.allTime,
      )) {
        final visible = fillUpsInPeriod(
          [
            _at('future', DateTime(2026, 10, 20, 9)),
            _at('present', DateTime(2026, 10, 1, 9)),
          ],
          period,
          now: now,
        );

        expect(visible.map((f) => f.id).toList(), ['present']);
      }
    });

    test('each rolling period keeps exactly its own window', () {
      final all = [
        _at('sixMonthsAgo', DateTime(2026, 4, 19, 14, 30)),
        _at('threeMonthsAgo', DateTime(2026, 7, 19, 14, 30)),
        _at('oneMonthAgo', DateTime(2026, 9, 19, 14, 30)),
        _at('today', DateTime(2026, 10, 19, 9)),
      ];

      expect(
        fillUpsInPeriod(all, FuelPeriod.oneMonth, now: now).map((f) => f.id),
        ['today', 'oneMonthAgo'],
      );
      expect(
        fillUpsInPeriod(all, FuelPeriod.threeMonths, now: now).map((f) => f.id),
        ['today', 'oneMonthAgo', 'threeMonthsAgo'],
      );
      expect(
        fillUpsInPeriod(all, FuelPeriod.sixMonths, now: now).map((f) => f.id),
        ['today', 'oneMonthAgo', 'threeMonthsAgo', 'sixMonthsAgo'],
      );
    });

    test('one year reaches a year back and no further', () {
      final all = [
        _at('twoYearsAgo', DateTime(2024, 10, 19, 14, 30)),
        _at('oneYearAgo', DateTime(2025, 10, 19, 14, 30)),
        _at('today', DateTime(2026, 10, 19, 9)),
      ];

      expect(
        fillUpsInPeriod(all, FuelPeriod.oneYear, now: now).map((f) => f.id),
        ['today', 'oneYearAgo'],
      );
    });

    test('All Time keeps records from months and years back', () {
      final all = [
        _at('old', DateTime(2019, 4, 2, 9)),
        _at('older', DateTime(2024, 12, 25, 9)),
        _at('recent', DateTime(2026, 10, 1, 9)),
      ];

      expect(
        fillUpsInPeriod(all, FuelPeriod.allTime, now: now).map((f) => f.id),
        ['recent', 'older', 'old'],
      );
    });

    test('records are ordered newest first, with an id tie-break', () {
      final sameInstant = DateTime(2026, 10, 10, 10);
      final visible = fillUpsInPeriod(
        [
          _at('eq-a', sameInstant),
          _at('eq-b', sameInstant),
          _at('older', DateTime(2026, 10, 9, 10)),
          _at('newer', DateTime(2026, 10, 11, 10)),
        ],
        FuelPeriod.oneMonth,
        now: now,
      );

      expect(visible.map((f) => f.id).toList(), ['newer', 'eq-b', 'eq-a', 'older']);
    });

    test('the order does not depend on the order of the input', () {
      final records = [
        _at('a', DateTime(2026, 10, 2, 9)),
        _at('b', DateTime(2026, 10, 12, 9)),
        _at('c', DateTime(2026, 10, 7, 9)),
      ];

      expect(
        fillUpsInPeriod(records.reversed.toList(), FuelPeriod.oneMonth, now: now)
            .map((f) => f.id),
        fillUpsInPeriod(records, FuelPeriod.oneMonth, now: now).map((f) => f.id),
      );
    });
  });

  group('fuelTotals', () {
    test('sums litres and costs, skipping missing costs', () {
      final totals = fuelTotals([
        _at('a', DateTime(2026, 10, 1), litres: 3.5, costInr: 350),
        _at('b', DateTime(2026, 10, 2), litres: 4.25, costInr: 425),
        _at('c', DateTime(2026, 10, 3), litres: 1.25),
      ]);

      expect(totals.litres, moreOrLessEquals(9.0));
      expect(totals.cost, moreOrLessEquals(775));
    });

    test('an empty set is zero litres and no cost, never a fabricated zero', () {
      final totals = fuelTotals(const []);

      expect(totals.litres, 0);
      expect(totals.cost, isNull);
    });
  });
}
