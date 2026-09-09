// T-202 -- the runnable mileage check.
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

  test('30 km/l: two full tanks 300 km apart, 10 L at the second', () {
    final fills = [
      fill(odometerKm: 10000, isFullTank: true, litres: 8.0),
      fill(odometerKm: 10300, isFullTank: true, litres: 10.0),
    ];
    final result = calc.intervals(fills);
    expect(result, hasLength(1));
    expect(result.single.kmPerLitre, 30.0);
    expect(calc.latestKmPerLitre(fills), 30.0);
  });

  test('a partial fill-up between two fulls is excluded', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: true),
      fill(odometerKm: 10150, isFullTank: false, litres: 5.0),
      fill(odometerKm: 10300, isFullTank: true, litres: 10.0),
    ]);
    expect(result, hasLength(1));
    expect(result.single.startOdometerKm, 10000);
    expect(result.single.endOdometerKm, 10300);
    expect(result.single.kmPerLitre, 30.0);
  });

  test('the first fill-up yields no figure (not zero, not error)', () {
    expect(
        calc.intervals([fill(odometerKm: 10000, isFullTank: true)]), isEmpty);
    expect(
        calc.latestKmPerLitre([fill(odometerKm: 10000, isFullTank: true)]),
        isNull);
  });

  test('a chain of partials between two fulls is ignored', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: true),
      fill(odometerKm: 10100, isFullTank: false),
      fill(odometerKm: 10200, isFullTank: false),
      fill(odometerKm: 10400, isFullTank: true, litres: 10.0),
    ]);
    expect(result, hasLength(1));
    expect(result.single.kmPerLitre, 40.0);
  });

  test('multiple full-to-full intervals produce one figure each', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: true),
      fill(odometerKm: 10300, isFullTank: true, litres: 10.0),
      fill(odometerKm: 10600, isFullTank: true, litres: 12.0),
    ]);
    expect(result.map((i) => i.kmPerLitre).toList(), [30.0, 25.0]);
  });

  test('a reset breaks the series; no pre-reset to post-reset interval', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: true),
      fill(odometerKm: 10300, isFullTank: true, litres: 10.0),
      fill(odometerKm: 5, isFullTank: true, odometerWasReset: true),
      fill(odometerKm: 305, isFullTank: true, litres: 10.0),
    ]);
    expect(result.map((i) => i.kmPerLitre).toList(), [30.0, 30.0]);
    for (final i in result) {
      expect(i.kmPerLitre, greaterThan(0));
      expect(i.endOdometerKm, greaterThan(i.startOdometerKm));
    }
  });

  test('a full-tank reset row becomes the new anchor (no figure itself)', () {
    final result = calc.intervals([
      fill(odometerKm: 200, isFullTank: true, odometerWasReset: true),
      fill(odometerKm: 500, isFullTank: true, litres: 10.0),
    ]);
    expect(result, hasLength(1));
    expect(result.single.startOdometerKm, 200);
    expect(result.single.kmPerLitre, 30.0);
  });

  test('partials immediately after a reset stay excluded', () {
    final result = calc.intervals([
      fill(odometerKm: 9000, isFullTank: true),
      fill(odometerKm: 100, isFullTank: true, odometerWasReset: true),
      fill(odometerKm: 200, isFullTank: false),
      fill(odometerKm: 400, isFullTank: true, litres: 10.0),
    ]);
    expect(result, hasLength(1));
    expect(result.single.startOdometerKm, 100);
    expect(result.single.kmPerLitre, 30.0);
  });

  test('equal odometer between two fulls yields no figure (not 0 km/l)', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: true),
      fill(odometerKm: 10000, isFullTank: true, litres: 10.0),
    ]);
    expect(result, isEmpty);
  });

  test('no negative mileage even without a reset flag (defensive)', () {
    final result = calc.intervals([
      fill(odometerKm: 10000, isFullTank: true),
      fill(odometerKm: 9000, isFullTank: true, litres: 10.0),
    ]);
    expect(result, isEmpty);
  });

  test('non-positive litres at the second full yields no figure', () {
    expect(
      calc.intervals([
        fill(odometerKm: 10000, isFullTank: true),
        fill(odometerKm: 10300, isFullTank: true, litres: 0.0),
      ]),
      isEmpty,
    );
    expect(
      calc.intervals([
        fill(odometerKm: 10000, isFullTank: true),
        fill(odometerKm: 10300, isFullTank: true, litres: -5.0),
      ]),
      isEmpty,
    );
  });

  test('unsorted timestamps are sorted defensively before computing', () {
    final early = DateTime(2026, 3, 1);
    final later = DateTime(2026, 3, 2);
    final result = calc.intervals([
      fill(odometerKm: 10300, isFullTank: true, litres: 10.0, at: later),
      fill(odometerKm: 10000, isFullTank: true, litres: 8.0, at: early),
    ]);
    expect(result, hasLength(1));
    expect(result.single.startOdometerKm, 10000);
    expect(result.single.kmPerLitre, 30.0);
  });
}
