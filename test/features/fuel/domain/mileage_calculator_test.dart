// Mileage calculation — consecutive-fill-up average (approved supersede
// of the former full-tank-to-full-tank rule).
//
// MainStnd semantics: a fuel entry records the fuel added at the PREVIOUS
// odometer point, consumed over the distance until the NEXT entry. So for
// consecutive valid entries:
//   mileage = (currentOdometer - previousOdometer) / previousFillUpLitres
// Full-tank status never gates mileage; partial fills are valid.
//
// Pure calculator tests: no Drift, no Firestore. The decreasing-odometer
// rejection is a write-path concern, asserted in
// test/features/fuel/data/fill_up_repository_test.dart.

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/fuel/domain/mileage_calculator.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';

void main() {
  const calc = MileageCalculator();

  var seq = 0;
  FillUp fill({
    required int odometerKm,
    required bool isFullTank,
    double litres = 10.0,
    bool odometerWasReset = false,
    DateTime? at,
  }) {
    final ts = at ?? DateTime(2026, 1, 1).add(Duration(days: seq++));
    return FillUp(
      id: 'f${ts.microsecondsSinceEpoch}',
      timestamp: ts,
      litres: litres,
      odometerKm: odometerKm,
      isFullTank: isFullTank,
      odometerWasReset: odometerWasReset,
    );
  }

  setUp(() => seq = 0);

  test('30 km/l: two fills 300 km apart, 10 L at the previous entry', () {
    final fills = [
      fill(odometerKm: 10000, isFullTank: true, litres: 10.0),
      // Second entry's litres is fuel for the NEXT interval, not this one.
      fill(odometerKm: 10300, isFullTank: true, litres: 7.5),
    ];
    final result = calc.intervals(fills);
    expect(result, hasLength(1));
    expect(result.single.kmPerLitre, 30.0);
    expect(calc.latestKmPerLitre(fills), 30.0);
  });

  test('5.15 L @ 300 -> 5.00 L @ 600 = 58.25 km/L (previous fuel)', () {
    final fills = [
      fill(odometerKm: 300, isFullTank: false, litres: 5.15),
      fill(odometerKm: 600, isFullTank: false, litres: 5.00),
    ];
    final result = calc.intervals(fills);
    expect(result, hasLength(1));
    // 300 / 5.15 = 58.2524...; current-litres semantics would give 60.0.
    expect(result.single.kmPerLitre, closeTo(58.25, 0.01));
    expect(result.single.kmPerLitre, closeTo(300 / 5.15, 1e-9));
  });

  test('5.00 L @ 600 -> 5.00 L @ 900 = 60.00 km/L', () {
    final fills = [
      fill(odometerKm: 600, isFullTank: false, litres: 5.00),
      // Next entry's litres is irrelevant to this interval.
      fill(odometerKm: 900, isFullTank: false, litres: 99.0),
    ];
    final result = calc.intervals(fills);
    expect(result, hasLength(1));
    expect(result.single.kmPerLitre, 60.0);
  });

  test('three-entry chain 5.15/5.00/5.00 gives 58.25 then 60.00', () {
    final fills = [
      fill(odometerKm: 300, isFullTank: true, litres: 5.15),
      fill(odometerKm: 600, isFullTank: false, litres: 5.00),
      // Last entry's litres fuels the interval after it (none here).
      fill(odometerKm: 900, isFullTank: true, litres: 99.0),
    ];
    final result = calc.intervals(fills);
    expect(result, hasLength(2));
    expect(result[0].kmPerLitre, closeTo(300 / 5.15, 1e-9));
    expect(result[1].kmPerLitre, 60.0);
    expect(calc.latestKmPerLitre(fills), 60.0);
    // Cumulative average across both intervals for reference:
    // 600 / (5.15 + 5.00) = 59.11 km/L.
    expect(600 / (5.15 + 5.00), closeTo(59.11, 0.01));
  });

  test('partial -> partial produces a figure from the previous litres', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: false, litres: 10.0),
      fill(odometerKm: 10200, isFullTank: false, litres: 7.0),
    ]);
    expect(result, hasLength(1));
    expect(result.single.startOdometerKm, 10000);
    expect(result.single.endOdometerKm, 10200);
    // 200 / 10 (previous), not 200 / 7 (current).
    expect(result.single.kmPerLitre, 20.0);
  });

  test('full -> partial produces a figure from the previous litres', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: true, litres: 5.0),
      fill(odometerKm: 10150, isFullTank: false, litres: 99.0),
    ]);
    expect(result, hasLength(1));
    // 150 / 5 (previous full), not 150 / 99 (current partial).
    expect(result.single.kmPerLitre, 30.0);
  });

  test('partial -> full produces a figure from the previous litres', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: false, litres: 10.0),
      fill(odometerKm: 10300, isFullTank: true, litres: 7.0),
    ]);
    expect(result, hasLength(1));
    // 300 / 10 (previous partial), not 300 / 7 (current full).
    expect(result.single.kmPerLitre, 30.0);
  });

  test('mixed partial/full chain: full-tank status does not matter', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: true, litres: 10.0),
      fill(odometerKm: 10100, isFullTank: false, litres: 5.0),
      fill(odometerKm: 10300, isFullTank: true, litres: 99.0),
    ]);
    // 100 / 10 = 10 (full -> partial), 200 / 5 = 40 (partial -> full).
    // Current-litres semantics would give 100/5=20 and 200/99.
    expect(result.map((i) => i.kmPerLitre).toList(), [10.0, 40.0]);
  });

  test('a chain of partial fills produces one figure each', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: false, litres: 10.0),
      fill(odometerKm: 10100, isFullTank: false, litres: 5.0),
      fill(odometerKm: 10200, isFullTank: false, litres: 20.0),
      fill(odometerKm: 10400, isFullTank: false, litres: 99.0),
    ]);
    // 100/10=10, 100/5=20, 200/20=10 (all previous litres).
    // Current-litres semantics would give [20, 5, ~2.02].
    expect(result.map((i) => i.kmPerLitre).toList(), [10.0, 20.0, 10.0]);
  });

  test('mixed full/partial chain measures every consecutive pair', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: true, litres: 10.0),
      fill(odometerKm: 10300, isFullTank: true, litres: 12.0),
      fill(odometerKm: 10600, isFullTank: false, litres: 99.0),
    ]);
    // 300/10=30, 300/12=25 (previous litres; last entry's 99 is unused).
    // Current-litres semantics would give [25, ~3.03].
    expect(result.map((i) => i.kmPerLitre).toList(), [30.0, 25.0]);
  });

  test('latestKmPerLitre uses the previous entry litres, not the last', () {
    final fills = [
      fill(odometerKm: 10000, isFullTank: false, litres: 10.0),
      fill(odometerKm: 10300, isFullTank: false, litres: 5.0),
      // Last entry's litres fuels the (nonexistent) next interval.
      fill(odometerKm: 10600, isFullTank: false, litres: 99.0),
    ];
    // Intervals: 300/10=30, 300/5=60. Latest is 60, not 300/99.
    expect(
      calc.intervals(fills).map((i) => i.kmPerLitre).toList(),
      [30.0, 60.0],
    );
    expect(calc.latestKmPerLitre(fills), 60.0);
  });

  test('the first fill-up yields no figure (not zero, not error)', () {
    expect(
        calc.intervals([fill(odometerKm: 10000, isFullTank: false)]), isEmpty);
    expect(
        calc.latestKmPerLitre([fill(odometerKm: 10000, isFullTank: false)]),
        isNull);
  });

  test('a reset breaks the series; no pre-reset to post-reset interval', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: false, litres: 10.0),
      // Closing entry's litres is irrelevant (previous 10 L is used).
      fill(odometerKm: 10300, isFullTank: false, litres: 99.0),
      fill(odometerKm: 5, isFullTank: false, litres: 10.0, odometerWasReset: true),
      fill(odometerKm: 305, isFullTank: false, litres: 99.0),
    ]);
    // 300/10=30 before reset, 300/10=30 after (reset anchor's 10 L).
    expect(result.map((i) => i.kmPerLitre).toList(), [30.0, 30.0]);
    for (final i in result) {
      expect(i.kmPerLitre, greaterThan(0));
      expect(i.endOdometerKm, greaterThan(i.startOdometerKm));
    }
  });

  test('a reset row becomes the new anchor (no figure itself)', () {
    final result = calc.intervals([
      fill(odometerKm: 200, isFullTank: false, litres: 10.0, odometerWasReset: true),
      // Closing entry's litres is irrelevant.
      fill(odometerKm: 500, isFullTank: false, litres: 99.0),
    ]);
    expect(result, hasLength(1));
    expect(result.single.startOdometerKm, 200);
    // 300 / 10 (reset anchor), not 300 / 99 (current).
    expect(result.single.kmPerLitre, 30.0);
  });

  test('fills after a reset are measured from the reset anchor', () {
    final result = calc.intervals([
      fill(odometerKm: 9000, isFullTank: false, litres: 99.0),
      fill(odometerKm: 100, isFullTank: false, litres: 10.0, odometerWasReset: true),
      fill(odometerKm: 200, isFullTank: false, litres: 10.0),
      // Last entry's litres is irrelevant.
      fill(odometerKm: 400, isFullTank: false, litres: 99.0),
    ]);
    expect(result.map((i) => i.startOdometerKm).toList(), [100, 200]);
    // 100/10=10 (reset anchor), 200/10=20 (previous). Current semantics
    // would give 100/10=10 then 200/99.
    expect(result.map((i) => i.kmPerLitre).toList(), [10.0, 20.0]);
  });

  test('equal odometer yields no figure (not 0 km/l)', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: false, litres: 10.0),
      fill(odometerKm: 10000, isFullTank: false, litres: 99.0),
    ]);
    expect(result, isEmpty);
  });

  test('no negative mileage even without a reset flag (defensive)', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: false, litres: 10.0),
      fill(odometerKm: 9000, isFullTank: false, litres: 99.0),
    ]);
    expect(result, isEmpty);
  });

  test('non-positive previous litres yields no figure', () {
    expect(
      calc.intervals([
        fill(odometerKm: 10000, isFullTank: false, litres: 0.0),
        fill(odometerKm: 10300, isFullTank: false, litres: 10.0),
      ]),
      isEmpty,
    );
    expect(
      calc.intervals([
        fill(odometerKm: 10000, isFullTank: false, litres: -5.0),
        fill(odometerKm: 10300, isFullTank: false, litres: 10.0),
      ]),
      isEmpty,
    );
  });

  test('current entry litres does not gate its own closing interval', () {
    // Previous fuel (10 L) is consumed over 300 km even though the closing
    // entry records 0 L (fuel for the next interval, which then has none).
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: false, litres: 10.0),
      fill(odometerKm: 10300, isFullTank: false, litres: 0.0),
    ]);
    expect(result, hasLength(1));
    expect(result.single.kmPerLitre, 30.0);
  });

  test('unsorted timestamps are sorted defensively before computing', () {
    final early = DateTime(2026, 3, 1);
    final later = DateTime(2026, 3, 2);
    final result = calc.intervals([
      // Later timestamp sorts second; its litres is irrelevant.
      fill(odometerKm: 10300, isFullTank: false, litres: 99.0, at: later),
      fill(odometerKm: 10000, isFullTank: false, litres: 10.0, at: early),
    ]);
    expect(result, hasLength(1));
    expect(result.single.startOdometerKm, 10000);
    // 300 / 10 (previous/early), not 300 / 99 (current/late).
    expect(result.single.kmPerLitre, 30.0);
  });

  test('latest returns the most recent interval figure', () {
    final fills = [
      fill(odometerKm: 10000, isFullTank: false, litres: 10.0),
      fill(odometerKm: 10300, isFullTank: false, litres: 20.0),
      // Last entry's litres is irrelevant.
      fill(odometerKm: 10700, isFullTank: false, litres: 99.0),
    ];
    // 300/10=30, 400/20=20.
    expect(calc.latestKmPerLitre(fills), 20.0);
  });

  group('averageKmPerLitre (dashboard cumulative average)', () {
    test('5.15 @ 300, 5.00 @ 600, 5.00 @ 900 -> 59.11', () {
      final fills = [
        fill(odometerKm: 300, isFullTank: false, litres: 5.15),
        fill(odometerKm: 600, isFullTank: false, litres: 5.00),
        fill(odometerKm: 900, isFullTank: false, litres: 5.00),
      ];
      // Intervals: 300/5.15 and 300/5.00; latest is 60.0.
      expect(calc.latestKmPerLitre(fills), 60.0);
      // Cumulative: 600 / (5.15 + 5.00) = 59.11; dashboard shows 59.1.
      final avg = calc.averageKmPerLitre(fills);
      expect(avg, isNotNull);
      expect(avg!, closeTo(600 / (5.15 + 5.00), 1e-9));
      expect(avg, closeTo(59.11, 0.01));
      expect(avg.toStringAsFixed(1), '59.1');
    });

    test('two entries: distance over previous fuel', () {
      final fills = [
        fill(odometerKm: 10000, isFullTank: false, litres: 10.0),
        // Closing litres fuels the next interval, not this one.
        fill(odometerKm: 10300, isFullTank: false, litres: 7.5),
      ];
      expect(calc.averageKmPerLitre(fills), 30.0);
    });

    test('final fill-up litres is excluded', () {
      final fills = [
        fill(odometerKm: 300, isFullTank: false, litres: 5.15),
        fill(odometerKm: 600, isFullTank: false, litres: 5.00),
        fill(odometerKm: 900, isFullTank: false, litres: 999.0),
      ];
      // Still 600 / (5.15 + 5.00); the 999 L is unconsumed.
      expect(
        calc.averageKmPerLitre(fills),
        closeTo(600 / (5.15 + 5.00), 1e-9),
      );
    });

    test('mixed partial/full is fuel-weighted, not a simple mean', () {
      final fills = [
        fill(odometerKm: 10000, isFullTank: true, litres: 10.0),
        fill(odometerKm: 10100, isFullTank: false, litres: 5.0),
        fill(odometerKm: 10300, isFullTank: true, litres: 99.0),
      ];
      // Intervals [10.0, 40.0]; simple mean would be 25, weighted is
      // (100 + 200) / (10 + 5) = 20.
      expect(calc.averageKmPerLitre(fills), 20.0);
    });

    test('reset series are combined only across valid intervals', () {
      final fills = [
        fill(odometerKm: 10000, isFullTank: false, litres: 10.0),
        fill(odometerKm: 10300, isFullTank: false, litres: 99.0),
        fill(
            odometerKm: 0,
            isFullTank: false,
            litres: 5.0,
            odometerWasReset: true),
        fill(odometerKm: 100, isFullTank: false, litres: 99.0),
      ];
      // Valid intervals: 300/10=30 and 100/5=20. No 10300 -> 0 interval.
      // (300 + 100) / (10 + 5) = 26.67.
      expect(
        calc.averageKmPerLitre(fills),
        closeTo(400 / 15, 1e-9),
      );
    });

    test('insufficient data returns null', () {
      expect(calc.averageKmPerLitre([]), isNull);
      expect(
        calc.averageKmPerLitre([fill(odometerKm: 10000, isFullTank: false)]),
        isNull,
      );
      // Equal odometer: no valid interval.
      expect(
        calc.averageKmPerLitre([
          fill(odometerKm: 10000, isFullTank: false, litres: 10.0),
          fill(odometerKm: 10000, isFullTank: false, litres: 10.0),
        ]),
        isNull,
      );
      // Non-positive previous fuel: no valid interval.
      expect(
        calc.averageKmPerLitre([
          fill(odometerKm: 10000, isFullTank: false, litres: 0.0),
          fill(odometerKm: 10300, isFullTank: false, litres: 10.0),
        ]),
        isNull,
      );
    });
  });
}
