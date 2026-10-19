// Rolling-period filtering for fuel history.
//
// The Fill-up History screen and the dashboard Fuel Summary are CALENDAR
// MONTH features (the current month, local time) and stay that way. This
// file is the other one: the Bike Detail screen's Fuel tab, which shows
// the same records over a SELECTABLE ROLLING PERIOD anchored to the
// current instant.
//
// Rolling means calendar arithmetic, never a day count: one month back
// from 31 March is the last valid day of February, not "30 days". The
// cutoffs keep the time of day, so the window slides with the clock
// instead of snapping to midnight.
//
// Everything here is pure and clock-injectable: pass `now` and the same
// input always produces the same output, which is what makes the window
// testable at a fixed instant.

import 'models/fill_up.dart';

/// The time range a fill-up list is filtered to.
///
/// The order is the order the dropdown shows them in, and
/// [FuelPeriod.oneMonth] is the default the Fuel tab opens with.
enum FuelPeriod {
  oneMonth('1 Month', 'LAST MONTH'),
  threeMonths('3 Months', 'LAST 3 MONTHS'),
  sixMonths('6 Months', 'LAST 6 MONTHS'),
  oneYear('1 Year', 'LAST YEAR'),
  allTime('All Time', 'ALL TIME');

  const FuelPeriod(this.optionLabel, this.periodLabel);

  /// Text of the dropdown option.
  final String optionLabel;

  /// Heading of the summary card for this period.
  final String periodLabel;
}

/// [at] minus [months] calendar months, clamped to the last valid day of
/// the target month, keeping the time of day.
///
/// Month arithmetic is calendar-aware, not a day count: 31 March minus
/// one month is 28 February (29 in a leap year), never "30 days back".
/// The month index is normalized by [DateTime], so crossing a year
/// boundary (subtracting from January) lands in December of the previous
/// year on its own.
DateTime subtractCalendarMonths(DateTime at, int months) {
  final target = DateTime(at.year, at.month - months, 1);
  final lastDay = DateTime(target.year, target.month + 1, 0).day;
  final day = at.day <= lastDay ? at.day : lastDay;
  return DateTime(
    target.year,
    target.month,
    day,
    at.hour,
    at.minute,
    at.second,
    at.millisecond,
    at.microsecond,
  );
}

/// [at] minus [years] calendar years, clamped to the last valid day of
/// the target month, keeping the time of day.
///
/// 29 February 2028 minus one year is 28 February 2027 — the leap day
/// has no counterpart, so the date clamps to the month's last valid day
/// instead of rolling forward into March.
DateTime subtractCalendarYears(DateTime at, int years) {
  final target = DateTime(at.year - years, at.month, 1);
  final lastDay = DateTime(target.year, target.month + 1, 0).day;
  final day = at.day <= lastDay ? at.day : lastDay;
  return DateTime(
    target.year,
    target.month,
    day,
    at.hour,
    at.minute,
    at.second,
    at.millisecond,
    at.microsecond,
  );
}

/// The inclusive lower bound of [period] at [now]; null for
/// [FuelPeriod.allTime].
///
/// The bound is the instant exactly one period back, so a record
/// timestamped exactly at the cutoff is inside the window.
DateTime? fuelPeriodCutoff(FuelPeriod period, DateTime now) {
  switch (period) {
    case FuelPeriod.oneMonth:
      return subtractCalendarMonths(now, 1);
    case FuelPeriod.threeMonths:
      return subtractCalendarMonths(now, 3);
    case FuelPeriod.sixMonths:
      return subtractCalendarMonths(now, 6);
    case FuelPeriod.oneYear:
      return subtractCalendarYears(now, 1);
    case FuelPeriod.allTime:
      return null;
  }
}

/// Fill-ups inside [period]'s rolling window at [now], newest first.
///
/// For a limited period the window is [cutoff, now]: the cutoff instant
/// is included, anything strictly older is out, and future-dated records
/// are out. [FuelPeriod.allTime] has no lower bound and no upper bound —
/// every stored record, exactly as saved.
///
/// The comparison uses the fill-up's own event timestamp in local time
/// (the same field and the same conversion the history rows display),
/// never the insertion or sync time.
List<FillUp> fillUpsInPeriod(
  List<FillUp> all,
  FuelPeriod period, {
  DateTime? now,
}) {
  final at = (now ?? DateTime.now()).toLocal();
  final cutoff = fuelPeriodCutoff(period, at);
  final inPeriod = <FillUp>[];
  for (final fillUp in all) {
    final recorded = fillUp.timestamp.toLocal();
    if (cutoff != null) {
      if (recorded.isBefore(cutoff)) continue;
      if (recorded.isAfter(at)) continue;
    }
    inPeriod.add(fillUp);
  }
  inPeriod.sort(compareFillUpsNewestFirst);
  return inPeriod;
}

/// Newest first by event timestamp; equal timestamps break by id
/// descending — the same deterministic order the per-bike query uses
/// ([FillUpRepository.readByBikeNewestFirst]), so the visible list keeps
/// that order no matter how the input was assembled.
int compareFillUpsNewestFirst(FillUp a, FillUp b) {
  final byTime = b.timestamp.compareTo(a.timestamp);
  if (byTime != 0) return byTime;
  return b.id.compareTo(a.id);
}

/// Totals over [fillUps]: litres always sum (required field); costs skip
/// nulls, and the cost is null when no record in range has one — never a
/// fabricated zero.
///
/// The one aggregation path: the history screen, the dashboard card and
/// the Fuel tab all sum the same records they display, through this
/// function.
({double litres, double? cost}) fuelTotals(List<FillUp> fillUps) {
  var litres = 0.0;
  var cost = 0.0;
  var hasCost = false;
  for (final fillUp in fillUps) {
    litres += fillUp.litres;
    final recorded = fillUp.costInr;
    if (recorded != null) {
      cost += recorded.toDouble();
      hasCost = true;
    }
  }
  return (litres: litres, cost: hasCost ? cost : null);
}
