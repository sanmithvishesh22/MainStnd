// Fill-up history newest-first ordering.
//
// Root cause: `FillUpRepository.readByBike` ordered by event timestamp ASC
// and `FillUpHistoryScreen` rendered rows in read order, so the oldest
// fill-up appeared first. The fix adds `readByBikeNewestFirst`
// (timestamp DESC, id DESC tie-break, same table/filter as `readByBike`)
// and switches only the history screen to it. `readByBike` stays
// oldest-first for the mileage calculator; monthly sums are
// order-independent.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/fuel/data/fill_up_repository.dart';
import 'package:mainstnd/features/fuel/domain/mileage_calculator.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';
import 'package:mainstnd/features/fuel/presentation/screens/fill_up_history_screen.dart';

FillUp _at({
  required String id,
  required DateTime timestamp,
  required double litres,
  required int odometerKm,
  num? costInr,
}) => FillUp(
  id: id,
  timestamp: timestamp,
  litres: litres,
  odometerKm: odometerKm,
  isFullTank: true,
  costInr: costInr,
);

/// Seeds chronologically with increasing odometers so the T-202
/// same-bike decreasing-odometer guard never fires; ordering assertions
/// then prove the read is by event timestamp, not insertion order.
///
/// Fixed October 2026 dates: this helper backs the repository-level group,
/// which passes its own `now` and therefore stays deterministic.
Future<void> _seedOct13x2PlusOct16(AppDatabase db, String bike) async {
  final repo = FillUpRepository(db);
  await repo.create(
    fillUp: _at(
      id: 'oct13-a',
      timestamp: DateTime(2026, 10, 13, 9, 0),
      litres: 3.15,
      odometerKm: 10000,
      costInr: 300,
    ),
    bikeId: bike,
    ownerUid: 'uid-1',
  );
  await repo.create(
    fillUp: _at(
      id: 'oct13-b',
      timestamp: DateTime(2026, 10, 13, 18, 30),
      litres: 3.15,
      odometerKm: 10300,
      costInr: 310,
    ),
    bikeId: bike,
    ownerUid: 'uid-1',
  );
  await repo.create(
    fillUp: _at(
      id: 'oct16',
      timestamp: DateTime(2026, 10, 16, 10, 0),
      litres: 1.0,
      odometerKm: 10600,
      costInr: 100,
    ),
    bikeId: bike,
    ownerUid: 'uid-1',
  );
}

Future<void> _pumpHistory(WidgetTester tester, AppDatabase db, String bike) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        home: Scaffold(body: FillUpHistoryScreen(uid: 'uid-1', bikeId: bike)),
      ),
    ),
  );
}

/// A day inside the current calendar month, local time.
///
/// The history screen shows the current calendar month only, so the
/// screen-level seeds are relative to the running month — a fixed month
/// would fall out of the window as soon as the calendar moved on.
DateTime _thisMonth(int day, {int hour = 9, int minute = 0}) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, day, hour, minute);
}

/// The `d/m/yyyy` label the history row renders for [at].
String _rowLabel(DateTime at) => '${at.day}/${at.month}/${at.year}';

/// The screen-level twin of [_seedOct13x2PlusOct16]: two entries on the
/// 13th and one on the 16th of the current calendar month.
Future<void> _seedThisMonth13x2Plus16(AppDatabase db, String bike) async {
  final repo = FillUpRepository(db);
  await repo.create(
    fillUp: _at(
      id: 'd13-a',
      timestamp: _thisMonth(13),
      litres: 3.15,
      odometerKm: 10000,
      costInr: 300,
    ),
    bikeId: bike,
    ownerUid: 'uid-1',
  );
  await repo.create(
    fillUp: _at(
      id: 'd13-b',
      timestamp: _thisMonth(13, hour: 18, minute: 30),
      litres: 3.15,
      odometerKm: 10300,
      costInr: 310,
    ),
    bikeId: bike,
    ownerUid: 'uid-1',
  );
  await repo.create(
    fillUp: _at(
      id: 'd16',
      timestamp: _thisMonth(16, hour: 10),
      litres: 1.0,
      odometerKm: 10600,
      costInr: 100,
    ),
    bikeId: bike,
    ownerUid: 'uid-1',
  );
}

/// Vertical centers of the history rows carrying [text], top to bottom.
List<double> _rowTopsFor(WidgetTester tester, String text) {
  final finder = find.textContaining(text);
  return [
    for (var i = 0; i < finder.evaluate().length; i++)
      tester.getCenter(finder.at(i)).dy,
  ];
}

void main() {
  group('readByBikeNewestFirst (database query ordering)', () {
    test('16 Oct sorts before 13 Oct entries by event timestamp', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _seedOct13x2PlusOct16(db, 'bike-1');

      final newest = await FillUpRepository(
        db,
      ).readByBikeNewestFirst('bike-1');
      expect(newest.map((f) => f.id).toList(), ['oct16', 'oct13-b', 'oct13-a']);
    });

    test('same calendar date orders by timestamp, newest first', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = FillUpRepository(db);
      await repo.create(
        fillUp: _at(
          id: 'morning',
          timestamp: DateTime(2026, 10, 13, 8, 0),
          litres: 3.15,
          odometerKm: 10000,
        ),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
      await repo.create(
        fillUp: _at(
          id: 'evening',
          timestamp: DateTime(2026, 10, 13, 20, 35),
          litres: 3.15,
          odometerKm: 10300,
        ),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );

      final newest = await repo.readByBikeNewestFirst('bike-1');
      expect(newest.map((f) => f.id).toList(), ['evening', 'morning']);
    });

    test('equal timestamps have deterministic id tie-break ordering', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = FillUpRepository(db);
      final at = DateTime(2026, 10, 13, 12, 0);
      await repo.create(
        fillUp: _at(
          id: 'eq-a',
          timestamp: at,
          litres: 5.0,
          odometerKm: 10000,
        ),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
      await repo.create(
        fillUp: _at(
          id: 'eq-b',
          timestamp: at,
          litres: 6.0,
          odometerKm: 10000,
        ),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );

      final first = await repo.readByBikeNewestFirst('bike-1');
      final second = await repo.readByBikeNewestFirst('bike-1');
      expect(first.map((f) => f.id).toList(), ['eq-b', 'eq-a']);
      // Deterministic across reads.
      expect(second.map((f) => f.id).toList(), first.map((f) => f.id).toList());
    });

    test('readByBike stays oldest-first for mileage input', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _seedOct13x2PlusOct16(db, 'bike-1');

      final repo = FillUpRepository(db);
      expect(
        (await repo.readByBike('bike-1')).map((f) => f.id).toList(),
        ['oct13-a', 'oct13-b', 'oct16'],
      );
      expect(
        (await repo.readByBikeNewestFirst('bike-1')).map((f) => f.id).toList(),
        ['oct16', 'oct13-b', 'oct13-a'],
      );

      // Same mileage either way: the calculator sorts defensively.
      const calc = MileageCalculator();
      expect(
        calc.averageKmPerLitre(await repo.readByBike('bike-1')),
        calc.averageKmPerLitre(await repo.readByBikeNewestFirst('bike-1')),
      );
    });

    test('monthly totals are identical regardless of input order', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _seedOct13x2PlusOct16(db, 'bike-1');

      final repo = FillUpRepository(db);
      final asc = await repo.readByBike('bike-1');
      final desc = await repo.readByBikeNewestFirst('bike-1');
      final now = DateTime(2026, 10, 20);
      final ascTotals = monthFuelSummary(asc, now: now);
      final descTotals = monthFuelSummary(desc, now: now);
      expect(descTotals.litres, moreOrLessEquals(ascTotals.litres));
      expect(descTotals.litres, moreOrLessEquals(3.15 + 3.15 + 1.0));
      expect(descTotals.cost!, moreOrLessEquals(ascTotals.cost!.toDouble()));
      expect(descTotals.cost!, moreOrLessEquals(300 + 310 + 100));
    });
  });

  group('history screen renders newest first', () {
    testWidgets('the 16th row appears before both 13th rows', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _seedThisMonth13x2Plus16(db, 'bike-1');

      await _pumpHistory(tester, db, 'bike-1');
      await tester.pumpAndSettle();

      // All three rows render with intact date + litres contracts.
      expect(find.textContaining(_rowLabel(_thisMonth(16))), findsOneWidget);
      expect(find.textContaining(_rowLabel(_thisMonth(13))), findsNWidgets(2));
      expect(find.textContaining('1.00 L'), findsOneWidget);
      expect(find.textContaining('3.15 L'), findsNWidgets(2));

      final y16 = tester
          .getCenter(find.textContaining(_rowLabel(_thisMonth(16))))
          .dy;
      final y13 = _rowTopsFor(tester, _rowLabel(_thisMonth(13)));
      expect(y13, hasLength(2));
      expect(y16, lessThan(y13[0]));
      expect(y16, lessThan(y13[1]));
    });

    testWidgets('same-date rows follow event-time order, newest first', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = FillUpRepository(db);
      await repo.create(
        fillUp: _at(
          id: 'morning',
          timestamp: _thisMonth(13, hour: 8),
          litres: 2.0,
          odometerKm: 10000,
        ),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
      await repo.create(
        fillUp: _at(
          id: 'evening',
          timestamp: _thisMonth(13, hour: 20, minute: 35),
          litres: 4.0,
          odometerKm: 10200,
        ),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );

      await _pumpHistory(tester, db, 'bike-1');
      await tester.pumpAndSettle();

      // Distinct litres disambiguate the two same-date rows.
      final yEvening = tester.getCenter(find.textContaining('4.00 L')).dy;
      final yMorning = tester.getCenter(find.textContaining('2.00 L')).dy;
      expect(yEvening, lessThan(yMorning));
    });
  });
}
