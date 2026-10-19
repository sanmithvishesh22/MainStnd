// Fill-up history is scoped to the CURRENT CALENDAR MONTH.
//
// The dashboard's Fuel Summary card is a month card, and the history it
// opens must show exactly the month it summarises: the first instant of
// the month inclusive to the first instant of the next month exclusive,
// in local time. Never a rolling 30-day window, never a day-number
// comparison.
//
// The visible rows and the summary card are computed from one and the same
// filtered collection, so litres and cost can never disagree with the rows
// beneath them.
//
// The unit group drives the filter with an explicit `now`, so the
// December -> January and year-boundary behaviour is deterministic; the
// widget group drives it with records placed around the real current
// month (previous / current / next), which is what the screen does.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/fuel/data/fill_up_repository.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';
import 'package:mainstnd/features/fuel/presentation/screens/fill_up_history_screen.dart';

/// A fixed day inside the current calendar month, local time.
DateTime _thisMonth(int day, {int hour = 9}) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, day, hour);
}

/// A fixed day inside the previous calendar month (month 0 rolls back into
/// December of the previous year).
DateTime _previousMonth(int day, {int hour = 9}) {
  final now = DateTime.now();
  return DateTime(now.year, now.month - 1, day, hour);
}

/// A fixed day inside the next calendar month (month 13 rolls forward into
/// January of the next year).
DateTime _nextMonth(int day, {int hour = 9}) {
  final now = DateTime.now();
  return DateTime(now.year, now.month + 1, day, hour);
}

FillUp _fillUp(
  String id,
  DateTime at, {
  double litres = 5,
  int odometerKm = 1000,
  num? costInr,
  bool isFullTank = true,
}) => FillUp(
  id: id,
  timestamp: at,
  litres: litres,
  odometerKm: odometerKm,
  isFullTank: isFullTank,
  costInr: costInr,
);

Future<void> _pumpHistory(
  WidgetTester tester,
  AppDatabase db,
  String bike, {
  Key? key,
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        home: Scaffold(
          body: FillUpHistoryScreen(
            key: key,
            uid: 'uid-1',
            bikeId: bike,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('calendar-month window (thisMonthFillUps)', () {
    final now = DateTime(2026, 10, 19, 14, 30);

    test('keeps every fill-up inside the current month', () {
      final month = thisMonthFillUps(
        [
          _fillUp('a', DateTime(2026, 10, 1, 8)),
          _fillUp('b', DateTime(2026, 10, 15, 12)),
          _fillUp('c', DateTime(2026, 10, 31, 23, 59)),
        ],
        now: now,
      );

      expect(month.map((f) => f.id).toList(), ['c', 'b', 'a']);
    });

    test('excludes the previous month', () {
      final month = thisMonthFillUps(
        [
          _fillUp('sept', DateTime(2026, 9, 30, 23, 59)),
          _fillUp('oct', DateTime(2026, 10, 1)),
        ],
        now: now,
      );

      expect(month.map((f) => f.id).toList(), ['oct']);
    });

    test('excludes the next month', () {
      final month = thisMonthFillUps(
        [
          _fillUp('oct', DateTime(2026, 10, 31, 23, 59, 59)),
          _fillUp('nov', DateTime(2026, 11, 1)),
        ],
        now: now,
      );

      expect(month.map((f) => f.id).toList(), ['oct']);
    });

    test('excludes the same month of the previous year', () {
      final month = thisMonthFillUps(
        [
          _fillUp('lastYear', DateTime(2025, 10, 19, 9)),
          _fillUp('thisYear', DateTime(2026, 10, 19, 9)),
        ],
        now: now,
      );

      expect(month.map((f) => f.id).toList(), ['thisYear']);
    });

    test('is a calendar window, not a rolling 30-day window', () {
      // 25 Sep is 24 days before 19 Oct: a rolling window would keep it,
      // the calendar month does not.
      final month = thisMonthFillUps(
        [
          _fillUp('rolling', DateTime(2026, 9, 25, 9)),
          _fillUp('calendar', DateTime(2026, 10, 1, 9)),
        ],
        now: now,
      );

      expect(month.map((f) => f.id).toList(), ['calendar']);
    });

    test('the window boundaries are start-inclusive and next-month-exclusive', () {
      expect(monthStart(now), DateTime(2026, 10, 1));
      expect(nextMonthStart(now), DateTime(2026, 11, 1));

      final month = thisMonthFillUps(
        [
          _fillUp('firstInstant', DateTime(2026, 10, 1)),
          _fillUp('lastInstant', DateTime(2026, 10, 31, 23, 59, 59, 999)),
          _fillUp('nextFirst', DateTime(2026, 11, 1)),
        ],
        now: now,
      );

      expect(month.map((f) => f.id).toList(), ['lastInstant', 'firstInstant']);
    });

    test('December rolls the window into January of the next year', () {
      final december = DateTime(2026, 12, 15);
      expect(monthStart(december), DateTime(2026, 12, 1));
      expect(nextMonthStart(december), DateTime(2027, 1, 1));

      final month = thisMonthFillUps(
        [
          _fillUp('nov30', DateTime(2026, 11, 30, 23, 59)),
          _fillUp('dec31', DateTime(2026, 12, 31, 23, 59)),
          _fillUp('jan01', DateTime(2027, 1, 1)),
        ],
        now: december,
      );

      expect(month.map((f) => f.id).toList(), ['dec31']);
    });

    test('January rolls the window into February of the same year', () {
      final january = DateTime(2027, 1, 5);
      expect(monthStart(january), DateTime(2027, 1, 1));
      expect(nextMonthStart(january), DateTime(2027, 2, 1));

      final month = thisMonthFillUps(
        [
          _fillUp('dec31', DateTime(2026, 12, 31, 23, 59)),
          _fillUp('jan31', DateTime(2027, 1, 31, 23, 59)),
          _fillUp('feb01', DateTime(2027, 2, 1)),
        ],
        now: january,
      );

      expect(month.map((f) => f.id).toList(), ['jan31']);
    });

    test('sorts newest first, with equal timestamps broken by id', () {
      final sameInstant = DateTime(2026, 10, 12, 10);
      final month = thisMonthFillUps(
        [
          _fillUp('eq-a', sameInstant),
          _fillUp('eq-b', sameInstant),
          _fillUp('older', DateTime(2026, 10, 11, 10)),
          _fillUp('newer', DateTime(2026, 10, 13, 10)),
        ],
        now: now,
      );

      expect(month.map((f) => f.id).toList(), ['newer', 'eq-b', 'eq-a', 'older']);
    });

    test('the summary totals cover exactly the filtered records', () {
      final all = [
        _fillUp('oct', DateTime(2026, 10, 5), litres: 3.5, costInr: 350),
        _fillUp('sept', DateTime(2026, 9, 5), litres: 9, costInr: 900),
        _fillUp('nov', DateTime(2026, 11, 5), litres: 7, costInr: 700),
      ];

      final totals = monthFuelSummary(all, now: now);
      expect(totals.litres, moreOrLessEquals(3.5));
      expect(totals.cost, moreOrLessEquals(350));
    });
  });

  group('history screen shows the current month only', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() => db.close());

    /// Previous month, this month (×2), next month — chronological, with
    /// increasing odometers so the T-202 guard never fires.
    ///
    /// Written through [WidgetTester.runAsync]: the Drift write round-trips
    /// a background isolate outside fake-async test time, so it has to be
    /// awaited in real time (the dashboard tests use the same pattern).
    Future<void> seedAroundCurrentMonth(WidgetTester tester, String bike) {
      return tester.runAsync(() async {
        final repo = FillUpRepository(db);
        await repo.create(
          fillUp: _fillUp(
            'prev',
            _previousMonth(10),
            litres: 9,
            odometerKm: 9000,
            costInr: 900,
          ),
          bikeId: bike,
          ownerUid: 'uid-1',
        );
        await repo.create(
          fillUp: _fillUp(
            'older',
            _thisMonth(5),
            litres: 3.5,
            odometerKm: 10000,
            costInr: 350,
          ),
          bikeId: bike,
          ownerUid: 'uid-1',
        );
        await repo.create(
          fillUp: _fillUp(
            'newer',
            _thisMonth(12),
            litres: 4.25,
            odometerKm: 10500,
            costInr: 425,
          ),
          bikeId: bike,
          ownerUid: 'uid-1',
        );
        await repo.create(
          fillUp: _fillUp(
            'next',
            _nextMonth(3),
            litres: 7,
            odometerKm: 11000,
            costInr: 700,
          ),
          bikeId: bike,
          ownerUid: 'uid-1',
        );
      });
    }

    testWidgets('rows from other months are not shown', (tester) async {
      await seedAroundCurrentMonth(tester, 'A');
      await _pumpHistory(tester, db, 'A');
      await tester.pumpAndSettle();

      // Only the two current-month rows.
      expect(find.textContaining('10000 km'), findsOneWidget);
      expect(find.textContaining('10500 km'), findsOneWidget);
      expect(find.textContaining('9000 km'), findsNothing);
      expect(find.textContaining('11000 km'), findsNothing);
    });

    testWidgets('rows are ordered newest first', (tester) async {
      await seedAroundCurrentMonth(tester, 'A');
      await _pumpHistory(tester, db, 'A');
      await tester.pumpAndSettle();

      final newerY = tester.getCenter(find.textContaining('10500 km')).dy;
      final olderY = tester.getCenter(find.textContaining('10000 km')).dy;
      expect(newerY, lessThan(olderY));
    });

    testWidgets('summary totals match the filtered rows', (tester) async {
      await seedAroundCurrentMonth(tester, 'A');
      await _pumpHistory(tester, db, 'A');
      await tester.pumpAndSettle();

      // 3.50 + 4.25 = 7.75 L and 350 + 425 = 775 rupees — the previous
      // and next month records are in neither total. (Over every record
      // the month would read 23.75 L and ₹2,375.00.)
      expect(find.text('7.75 L'), findsOneWidget);
      expect(find.text('₹775.00'), findsOneWidget);
      expect(find.text('23.75 L'), findsNothing);
      expect(find.text('₹2,375.00'), findsNothing);
    });

    testWidgets('a bike with only older records shows the month empty state', (
      tester,
    ) async {
      await tester.runAsync(
        () => FillUpRepository(db).create(
          fillUp: _fillUp(
            'prev',
            _previousMonth(10),
            litres: 9,
            odometerKm: 9000,
          ),
          bikeId: 'A',
          ownerUid: 'uid-1',
        ),
      );

      await _pumpHistory(tester, db, 'A');
      await tester.pumpAndSettle();

      expect(find.text('No fill-ups this month yet.'), findsOneWidget);
      expect(find.textContaining('9000 km'), findsNothing);
      // The summary still reads zero for this month.
      expect(find.text('0.00 L'), findsOneWidget);
    });

    testWidgets('a bike with no records at all keeps its own empty state', (
      tester,
    ) async {
      await _pumpHistory(tester, db, 'A');
      await tester.pumpAndSettle();

      expect(find.text('No fill-ups yet for this bike.'), findsOneWidget);
      expect(find.text('No fill-ups this month yet.'), findsNothing);
    });

    testWidgets('a fill-up added later in the month shows on the next open', (
      tester,
    ) async {
      await seedAroundCurrentMonth(tester, 'A');
      await _pumpHistory(tester, db, 'A', key: const ValueKey('first'));
      await tester.pumpAndSettle();
      expect(find.textContaining('12000 km'), findsNothing);

      await tester.runAsync(
        () => FillUpRepository(db).create(
          fillUp: _fillUp(
            'fresh',
            _thisMonth(20),
            litres: 2,
            odometerKm: 12000,
          ),
          bikeId: 'A',
          ownerUid: 'uid-1',
        ),
      );

      // Re-opening the history re-reads the rows: the new current-month
      // record is there, and the next-month one still is not.
      await _pumpHistory(tester, db, 'A', key: const ValueKey('second'));
      await tester.pumpAndSettle();

      expect(find.textContaining('12000 km'), findsOneWidget);
      expect(find.textContaining('11000 km'), findsNothing);
    });
  });
}
