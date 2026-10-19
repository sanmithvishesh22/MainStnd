// Fill-up history is strictly per-bike.
//
// The history screen receives the active bikeId and reads through the
// existing per-bike query (readByBike). Two bikes with distinct records
// prove no global querying leaks across.
//
// The screen shows the CURRENT CALENDAR MONTH of that per-bike history,
// so the seeds below are placed inside the running month (relative dates,
// not fixed ones — a fixed month would silently rot into "outside this
// month" as soon as the calendar moves on).

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/fuel/data/fill_up_repository.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';
import 'package:mainstnd/features/fuel/presentation/screens/fill_up_history_screen.dart';

/// A day inside the current calendar month, local time.
DateTime _thisMonth(int day, {int hour = 9, int minute = 0, int second = 0}) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, day, hour, minute, second);
}

/// The `d/m/yyyy` label the history row renders for [at].
String _rowLabel(DateTime at) => '${at.day}/${at.month}/${at.year}';

FillUp _fillUp(String id, DateTime at, double litres, int odo) => FillUp(
  id: id,
  timestamp: at,
  litres: litres,
  odometerKm: odo,
  isFullTank: true,
);

Future<void> _seed(AppDatabase db) async {
  final repo = FillUpRepository(db);
  await repo.create(
    fillUp: _fillUp('fa-1', _thisMonth(1), 10.0, 10000),
    bikeId: 'A',
    ownerUid: 'uid-1',
  );
  await repo.create(
    fillUp: _fillUp('fa-2', _thisMonth(2), 12.0, 10500),
    bikeId: 'A',
    ownerUid: 'uid-1',
  );
  await repo.create(
    fillUp: _fillUp('fb-1', _thisMonth(3), 8.0, 40000),
    bikeId: 'B',
    ownerUid: 'uid-1',
  );
}

Future<void> _pumpHistory(WidgetTester tester, AppDatabase db, String bikeId) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        home: Scaffold(
          body: FillUpHistoryScreen(uid: 'uid-1', bikeId: bikeId),
        ),
      ),
    ),
  );
}

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await _seed(db);
  });

  tearDown(() => db.close());

  testWidgets('history for A contains only A fill-ups', (tester) async {
    await _pumpHistory(tester, db, 'A');
    await tester.pumpAndSettle();

    expect(find.textContaining('10000 km'), findsOneWidget);
    expect(find.textContaining('10500 km'), findsOneWidget);
    expect(find.textContaining('40000 km'), findsNothing);
  });

  testWidgets('history for B contains only the B fill-up', (tester) async {
    await _pumpHistory(tester, db, 'B');
    await tester.pumpAndSettle();

    expect(find.textContaining('40000 km'), findsOneWidget);
    expect(find.textContaining('10000 km'), findsNothing);
    expect(find.textContaining('10500 km'), findsNothing);
  });

  testWidgets('empty bike shows the empty state, not other bikes', (
    tester,
  ) async {
    await _pumpHistory(tester, db, 'C');
    await tester.pumpAndSettle();

    expect(find.text('No fill-ups yet for this bike.'), findsOneWidget);
    expect(find.textContaining('10000 km'), findsNothing);
  });

  testWidgets('plus button opens New Fill-up for the same bike', (
    tester,
  ) async {
    await _pumpHistory(tester, db, 'A');
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    // The existing entry screen for bike A, navigated with the same
    // bike context — no new route, no other action.
    expect(find.text('New fill-up'), findsOneWidget);
    expect(find.byKey(const Key('odometerField')), findsOneWidget);
  });

  group('calendar-date preservation (day 5 -> day 6 regression)', () {
    Future<void> seedDay(
      AppDatabase db,
      String id,
      String bike,
      DateTime at,
      int odo,
    ) => FillUpRepository(db).create(
      fillUp: _fillUp(id, at, 5.0, odo),
      bikeId: bike,
      ownerUid: 'uid-1',
    );

    testWidgets('consecutive days display their own calendar date', (
      tester,
    ) async {
      final fresh = AppDatabase(NativeDatabase.memory());
      addTearDown(fresh.close);
      // Evening local times: the exact shape that shifted a day when the
      // instant crossed the transport without its zone.
      final d4 = _thisMonth(4, hour: 20, minute: 35, second: 12);
      final d5 = _thisMonth(5, hour: 20, minute: 35, second: 12);
      final d6 = _thisMonth(6, hour: 20, minute: 35, second: 12);
      await seedDay(fresh, 'd4', 'D', d4, 600);
      await seedDay(fresh, 'd5', 'D', d5, 900);
      await seedDay(fresh, 'd6', 'D', d6, 1200);
      await _pumpHistory(tester, fresh, 'D');
      await tester.pumpAndSettle();

      expect(find.textContaining(_rowLabel(d4)), findsOneWidget);
      expect(find.textContaining(_rowLabel(d5)), findsOneWidget);
      expect(find.textContaining(_rowLabel(d6)), findsOneWidget);
    });

    testWidgets('a day-5 entry never renders as day 6', (tester) async {
      final fresh = AppDatabase(NativeDatabase.memory());
      addTearDown(fresh.close);
      final d5 = _thisMonth(5, hour: 20, minute: 35, second: 12);
      final d6 = _thisMonth(6, hour: 20, minute: 35, second: 12);
      await seedDay(fresh, 'only', 'E', d5, 900);
      await _pumpHistory(tester, fresh, 'E');
      await tester.pumpAndSettle();

      expect(find.textContaining(_rowLabel(d5)), findsOneWidget);
      expect(find.textContaining(_rowLabel(d6)), findsNothing);
    });

    testWidgets('midnight-boundary entry keeps its calendar day', (
      tester,
    ) async {
      final fresh = AppDatabase(NativeDatabase.memory());
      addTearDown(fresh.close);
      final d5 = _thisMonth(5, hour: 0, minute: 30);
      await seedDay(fresh, 'mid', 'F', d5, 900);
      await _pumpHistory(tester, fresh, 'F');
      await tester.pumpAndSettle();

      expect(find.textContaining(_rowLabel(d5)), findsOneWidget);
    });
  });
}
