// Fill-up history is strictly per-bike.
//
// The history screen receives the active bikeId and reads through the
// existing per-bike query (readByBike). Two bikes with distinct records
// prove no global querying leaks across.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/fuel/data/fill_up_repository.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';
import 'package:mainstnd/features/fuel/presentation/screens/fill_up_history_screen.dart';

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
    fillUp: _fillUp('fa-1', DateTime(2026, 9, 1), 10.0, 10000),
    bikeId: 'A',
    ownerUid: 'uid-1',
  );
  await repo.create(
    fillUp: _fillUp('fa-2', DateTime(2026, 9, 2), 12.0, 10500),
    bikeId: 'A',
    ownerUid: 'uid-1',
  );
  await repo.create(
    fillUp: _fillUp('fb-1', DateTime(2026, 9, 3), 8.0, 40000),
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

  group('calendar-date preservation (5 Oct -> 6 Oct regression)', () {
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

    testWidgets('4/5/6 Oct entries display their own calendar date', (
      tester,
    ) async {
      final fresh = AppDatabase(NativeDatabase.memory());
      addTearDown(fresh.close);
      // Evening local times: the exact shape that shifted a day when the
      // instant crossed the transport without its zone.
      await seedDay(fresh, 'd4', 'D', DateTime(2026, 10, 4, 20, 35, 12), 600);
      await seedDay(fresh, 'd5', 'D', DateTime(2026, 10, 5, 20, 35, 12), 900);
      await seedDay(fresh, 'd6', 'D', DateTime(2026, 10, 6, 20, 35, 12), 1200);
      await _pumpHistory(tester, fresh, 'D');
      await tester.pumpAndSettle();

      expect(find.textContaining('4/10/2026'), findsOneWidget);
      expect(find.textContaining('5/10/2026'), findsOneWidget);
      expect(find.textContaining('6/10/2026'), findsOneWidget);
    });

    testWidgets('a 5 Oct entry never renders as 6 Oct', (tester) async {
      final fresh = AppDatabase(NativeDatabase.memory());
      addTearDown(fresh.close);
      await seedDay(fresh, 'only', 'E', DateTime(2026, 10, 5, 20, 35, 12), 900);
      await _pumpHistory(tester, fresh, 'E');
      await tester.pumpAndSettle();

      expect(find.textContaining('5/10/2026'), findsOneWidget);
      expect(find.textContaining('6/10/2026'), findsNothing);
    });

    testWidgets('midnight-boundary entry keeps its calendar day', (
      tester,
    ) async {
      final fresh = AppDatabase(NativeDatabase.memory());
      addTearDown(fresh.close);
      await seedDay(fresh, 'mid', 'F', DateTime(2026, 10, 5, 0, 30), 900);
      await _pumpHistory(tester, fresh, 'F');
      await tester.pumpAndSettle();

      expect(find.textContaining('5/10/2026'), findsOneWidget);
    });
  });
}
