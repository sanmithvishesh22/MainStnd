// T-402 — interrupted-ride choice UI tests.
//
// Panel under test with an in-memory database, real repository, and
// fake probe/tasks. An interrupted ride (via the real recovery scan)
// must surface the explicit resume/finalise/discard choice — never
// the idle Start screen, never an automatic resume. Same async-zone
// discipline as the Slice 4 panel tests.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/rides/data/ride_recorder.dart';
import 'package:mainstnd/features/rides/data/ride_repository.dart';
import 'package:mainstnd/features/rides/domain/models/ride.dart';
import 'package:mainstnd/features/rides/presentation/providers/ride_providers.dart';
import 'package:mainstnd/features/rides/presentation/screens/ride_recording_panel.dart';

import 'fake_recording.dart';

void main() {
  late AppDatabase db;
  late RideRepository rides;
  late FakeProbe probe;
  late FakeTasks tasks;
  late ProviderContainer container;

  RideRecorder recorder() =>
      RideRecorder(rides: rides, probe: probe, tasks: tasks);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    rides = RideRepository(db);
    probe = FakeProbe();
    tasks = FakeTasks();
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> pumpPanel(WidgetTester tester, {String bikeId = 'bike-1'}) async {
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        rideRecorderProvider.overrideWithValue(recorder()),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(body: RideRecordingPanel(bikeId: bikeId, uid: 'uid-1')),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump();
  }

  /// A killed session: one recording ride with a point, then the real
  /// recovery scan. Runs inside the tester's async zone so drift
  /// writes complete in the real zone. Returns the interrupted ride id.
  Future<String> killSession(
    WidgetTester tester, {
    String bikeId = 'bike-1',
  }) async {
    return (await tester.runAsync(() async {
      final ride = await rides.startRide(bikeId: bikeId);
      await rides.appendPoint(
        rideId: ride.id,
        latitude: 12.9716,
        longitude: 77.5946,
        providerTimestamp: DateTime(2026, 10, 2, 12),
      );
      await rides.recoverInterruptedRides();
      return ride.id;
    }))!;
  }

  testWidgets('interrupted ride shows the choice, never idle Start',
      (tester) async {
    await killSession(tester);
    await pumpPanel(tester);

    expect(find.text('Start ride'), findsNothing);
    expect(find.text('Resume ride'), findsOneWidget);
    expect(find.text('Finalise ride'), findsOneWidget);
    expect(find.text('Discard'), findsOneWidget);
    expect(find.textContaining('Ride interrupted'), findsOneWidget);
    expect(find.textContaining('1 points kept'), findsOneWidget);
  });

  testWidgets('resume restarts the service and returns to recording',
      (tester) async {
    final id = await killSession(tester);
    await pumpPanel(tester);

    await tapAndSettle(tester, find.text('Resume ride'));

    expect(tasks.calls, contains('start'));
    expect(find.text('Stop ride'), findsOneWidget);
    expect(
      await tester.runAsync(() => rides.getRide(id).then((r) => r?.status)),
      RideStatus.recording,
    );
  });

  testWidgets('resume blocked by prerequisites keeps the choice with truth',
      (tester) async {
    final id = await killSession(tester);
    probe.services = false;
    await pumpPanel(tester);

    await tapAndSettle(tester, find.text('Resume ride'));

    expect(find.text('Turn on device location (GPS).'), findsOneWidget);
    expect(find.text('Resume ride'), findsOneWidget);
    expect(tasks.calls, isNot(contains('start')));
    expect(
      await tester.runAsync(() => rides.getRide(id).then((r) => r?.status)),
      RideStatus.interrupted,
    );
  });

  testWidgets('finalise keeps points and returns to idle', (tester) async {
    final id = await killSession(tester);
    await pumpPanel(tester);

    await tapAndSettle(tester, find.text('Finalise ride'));

    expect(find.text('Start ride'), findsOneWidget);
    final row = await tester.runAsync(() => rides.getRide(id));
    expect(row?.status, RideStatus.finalized);
    expect(row?.pointCount, 1);
  });

  testWidgets('discard deletes the ride and returns to idle', (tester) async {
    final id = await killSession(tester);
    await pumpPanel(tester);

    await tapAndSettle(tester, find.text('Discard'));

    expect(find.text('Start ride'), findsOneWidget);
    expect(await tester.runAsync(() => rides.getRide(id)), isNull);
  });

  testWidgets('foreign-bike interruption names the other bike', (tester) async {
    await killSession(tester, bikeId: 'bike-2');
    await pumpPanel(tester, bikeId: 'bike-1');

    expect(find.text('Resume ride'), findsOneWidget);
    expect(find.textContaining('another bike'), findsOneWidget);
    expect(find.text('Start ride'), findsNothing);
  });
}
