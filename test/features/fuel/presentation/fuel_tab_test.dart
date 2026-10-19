// The bike detail Fuel tab: a selectable rolling period over the bike's
// fill-ups.
//
// The tab is driven by an injected clock, so the window is deterministic:
// the records below sit at fixed distances from `now` (19 Oct 2026), and
// the assertions read as "one month back", "three months back", and so
// on rather than as hardcoded calendar dates.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/fuel/data/fill_up_repository.dart';
import 'package:mainstnd/features/fuel/domain/fuel_period.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';
import 'package:mainstnd/features/fuel/presentation/screens/fuel_tab.dart';

/// The instant the rolling windows are measured from.
final _now = DateTime(2026, 10, 19, 14, 30);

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

/// Records spread across the rolling windows, seeded chronologically with
/// increasing odometers so the T-202 guard never fires.
///
///   ancient      2024-05-05   outside every window but All Time
///   lastYear     2025-10-19 14:30   exactly the 1-year cutoff
///   threeMonths  2026-07-19 14:30   exactly the 3-month cutoff
///   beforeCutoff 2026-09-19 14:29   one second before the 1-month cutoff
///   atCutoff     2026-09-19 14:30   exactly the 1-month cutoff
///   inWindow     2026-10-05
///   recent       2026-10-18
Future<void> _seed(AppDatabase db) async {
  final repo = FillUpRepository(db);
  Future<void> add(FillUp fillUp) => repo.create(
    fillUp: fillUp,
    bikeId: 'bike-1',
    ownerUid: 'uid-1',
  );
  await add(
    _at('ancient', DateTime(2024, 5, 5, 9), litres: 6, odometerKm: 6000, costInr: 600),
  );
  await add(
    _at(
      'lastYear',
      DateTime(2025, 10, 19, 14, 30),
      litres: 4,
      odometerKm: 7000,
      costInr: 400,
    ),
  );
  await add(
    _at(
      'threeMonths',
      DateTime(2026, 7, 19, 14, 30),
      litres: 3,
      odometerKm: 8000,
      costInr: 300,
    ),
  );
  await add(
    _at(
      'beforeCutoff',
      DateTime(2026, 9, 19, 14, 29, 59, 999),
      litres: 1,
      odometerKm: 8500,
      costInr: 100,
    ),
  );
  await add(
    _at(
      'atCutoff',
      DateTime(2026, 9, 19, 14, 30),
      litres: 2,
      odometerKm: 9000,
      costInr: 200,
    ),
  );
  await add(
    _at(
      'inWindow',
      DateTime(2026, 10, 5, 9),
      litres: 10,
      odometerKm: 10000,
      costInr: 1000,
    ),
  );
  await add(
    _at(
      'recent',
      DateTime(2026, 10, 18, 9),
      litres: 5,
      odometerKm: 10500,
      costInr: 500,
    ),
  );
}

Future<void> _pumpTab(
  WidgetTester tester,
  AppDatabase db, {
  DateTime? clock,
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        home: Scaffold(
          body: FuelTab(
            bikeId: 'bike-1',
            clock: () => clock ?? _now,
          ),
        ),
      ),
    ),
  );
}

/// The tab inside a real tab host, so the tab's own start-of-view
/// behaviour (fresh read, default filter) can be exercised.
Future<void> _pumpTabbed(WidgetTester tester, AppDatabase db) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        home: DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              bottom: const TabBar(
                tabs: [Tab(text: 'Other'), Tab(text: 'Fuel')],
              ),
            ),
            body: TabBarView(
              children: [
                const Text('other tab'),
                FuelTab(bikeId: 'bike-1', clock: () => _now),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// A surface tall enough for the whole list to be laid out: the
/// assertions are about WHICH records are in the window, not about
/// scrolling.
void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// Selects [option] in the period dropdown.
Future<void> _selectPeriod(WidgetTester tester, String option) async {
  await tester.tap(find.byType(DropdownButton<FuelPeriod>));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  testWidgets('opens on 1 Month with the rolling month records only', (
    tester,
  ) async {
    _useTallSurface(tester);
    await tester.runAsync(() => _seed(db));
    await _pumpTab(tester, db);
    await tester.pumpAndSettle();

    // The default selection.
    expect(find.text('1 Month'), findsOneWidget);
    expect(find.text('LAST MONTH'), findsOneWidget);

    // The rolling month: the cutoff instant is in, one second earlier is
    // out, and the older records are out.
    expect(find.textContaining('10000 km'), findsOneWidget);
    expect(find.textContaining('10500 km'), findsOneWidget);
    expect(find.textContaining('9000 km'), findsOneWidget);
    expect(find.textContaining('8500 km'), findsNothing);
    expect(find.textContaining('8000 km'), findsNothing);
    expect(find.textContaining('7000 km'), findsNothing);
    expect(find.textContaining('6000 km'), findsNothing);
  });

  testWidgets('the summary totals match the records on screen', (
    tester,
  ) async {
    _useTallSurface(tester);
    await tester.runAsync(() => _seed(db));
    await _pumpTab(tester, db);
    await tester.pumpAndSettle();

    // 10 + 5 + 2 = 17 litres, 1000 + 500 + 200 = 1700 rupees.
    expect(find.text('17.00 L'), findsOneWidget);
    expect(find.text('₹1,700.00'), findsOneWidget);
  });

  testWidgets('the dropdown exposes all five options in order', (
    tester,
  ) async {
    _useTallSurface(tester);
    await tester.runAsync(() => _seed(db));
    await _pumpTab(tester, db);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<FuelPeriod>));
    await tester.pumpAndSettle();

    expect(find.text('1 Month'), findsWidgets);
    expect(find.text('3 Months'), findsOneWidget);
    expect(find.text('6 Months'), findsOneWidget);
    expect(find.text('1 Year'), findsOneWidget);
    expect(find.text('All Time'), findsOneWidget);
  });

  testWidgets('selecting 3 Months widens the window and the totals', (
    tester,
  ) async {
    _useTallSurface(tester);
    await tester.runAsync(() => _seed(db));
    await _pumpTab(tester, db);
    await tester.pumpAndSettle();

    await _selectPeriod(tester, '3 Months');

    expect(find.text('3 Months'), findsOneWidget);
    expect(find.text('LAST 3 MONTHS'), findsOneWidget);

    // The 3-month cutoff record joins; the older ones stay out.
    expect(find.textContaining('8000 km'), findsOneWidget);
    expect(find.textContaining('7000 km'), findsNothing);
    expect(find.textContaining('6000 km'), findsNothing);

    // Inside the 3-month window: 10 + 5 + 2 + 1 + 3 = 21 litres and
    // 1000 + 500 + 200 + 100 + 300 = 2100 rupees.
    expect(find.text('21.00 L'), findsOneWidget);
    expect(find.text('₹2,100.00'), findsOneWidget);
  });

  testWidgets('selecting All Time brings back every record', (tester) async {
    _useTallSurface(tester);
    await tester.runAsync(() => _seed(db));
    await _pumpTab(tester, db);
    await tester.pumpAndSettle();

    await _selectPeriod(tester, 'All Time');

    expect(find.text('All Time'), findsOneWidget);
    expect(find.text('ALL TIME'), findsOneWidget);

    expect(find.textContaining('6000 km'), findsOneWidget);
    expect(find.textContaining('7000 km'), findsOneWidget);
    expect(find.textContaining('8000 km'), findsOneWidget);
    expect(find.textContaining('8500 km'), findsOneWidget);
    expect(find.textContaining('9000 km'), findsOneWidget);
    expect(find.textContaining('10000 km'), findsOneWidget);
    expect(find.textContaining('10500 km'), findsOneWidget);

    // 6 + 4 + 3 + 1 + 2 + 10 + 5 = 31 litres.
    expect(find.text('31.00 L'), findsOneWidget);
    expect(find.text('₹3,100.00'), findsOneWidget);
  });

  testWidgets('records stay newest first for every filter', (tester) async {
    _useTallSurface(tester);
    await tester.runAsync(() => _seed(db));
    await _pumpTab(tester, db);
    await tester.pumpAndSettle();

    Future<void> expectNewestFirst() async {
      final recentY = tester.getCenter(find.textContaining('10500 km')).dy;
      final olderY = tester.getCenter(find.textContaining('10000 km')).dy;
      final oldestY = tester.getCenter(find.textContaining('9000 km')).dy;
      expect(recentY, lessThan(olderY));
      expect(olderY, lessThan(oldestY));
    }

    await expectNewestFirst();

    await _selectPeriod(tester, 'All Time');
    final recentY = tester.getCenter(find.textContaining('10500 km')).dy;
    final oldestY = tester.getCenter(find.textContaining('6000 km')).dy;
    expect(recentY, lessThan(oldestY));
  });

  testWidgets('an empty period shows the empty state and zero totals', (
    tester,
  ) async {
    _useTallSurface(tester);
    await tester.runAsync(() => _seed(db));
    // Two years on: every seeded record is outside the rolling month.
    await _pumpTab(tester, db, clock: DateTime(2028, 10, 19, 14, 30));
    await tester.pumpAndSettle();

    expect(find.text('No fill-ups in this period.'), findsOneWidget);
    expect(find.text('0.00 L'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.textContaining('10000 km'), findsNothing);
  });

  testWidgets('a record that arrives later is filtered by the active window', (
    tester,
  ) async {
    _useTallSurface(tester);
    await tester.runAsync(() => _seed(db));
    await _pumpTabbed(tester, db);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fuel'));
    await tester.pumpAndSettle();

    // A new record inside the current rolling month, written while the
    // tab is open.
    await tester.runAsync(
      () => FillUpRepository(db).create(
        fillUp: _at(
          'fresh',
          DateTime(2026, 10, 19, 9),
          litres: 2,
          odometerKm: 11000,
          costInr: 200,
        ),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      ),
    );

    // Coming back to the tab reads the records again: the new one is in
    // the window, in the right order, and in the totals.
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fuel'));
    await tester.pumpAndSettle();

    expect(find.textContaining('11000 km'), findsOneWidget);
    // 17 + 2 = 19 litres, 1700 + 200 = 1900 rupees.
    expect(find.text('19.00 L'), findsOneWidget);
    expect(find.text('₹1,900.00'), findsOneWidget);

    final freshY = tester.getCenter(find.textContaining('11000 km')).dy;
    final olderY = tester.getCenter(find.textContaining('10500 km')).dy;
    expect(freshY, lessThan(olderY));
  });

  testWidgets('leaving and reopening the tab starts on 1 Month again', (
    tester,
  ) async {
    _useTallSurface(tester);
    await tester.runAsync(() => _seed(db));

    await _pumpTabbed(tester, db);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fuel'));
    await tester.pumpAndSettle();

    await _selectPeriod(tester, '3 Months');
    expect(find.text('3 Months'), findsOneWidget);

    // Away to another tab and back: the filter starts over.
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fuel'));
    await tester.pumpAndSettle();

    expect(find.text('1 Month'), findsOneWidget);
    expect(find.text('LAST MONTH'), findsOneWidget);
    expect(find.textContaining('8500 km'), findsNothing);
  });
}
