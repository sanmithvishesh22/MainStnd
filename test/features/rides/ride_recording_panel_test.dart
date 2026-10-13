// T-401 Slice 4 — recording panel widget tests.
//
// Panel under test with an in-memory database, real repository, and
// fake probe/tasks. No plugin channels, no GPS, no service: start and
// stop flow through the real recorder boundary, and every UI state is
// re-derived from the database.
//
// Async-zones note (same as the document/service entry tests): drift
// writes complete in the real zone, so taps that write and direct
// repository calls run through `tester.runAsync`; reads settle with an
// ordinary pump.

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

/// Recorder whose stop always fails, to prove the panel surfaces the
/// failure instead of claiming a finalize that never happened.
class StopThrowingRecorder extends RideRecorder {
  StopThrowingRecorder({
    required super.rides,
    required super.probe,
    required super.tasks,
  });

  @override
  Future<Ride> stopRecording(String rideId, {required String ownerUid}) =>
      throw StateError('stop failed');
}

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

  Future<void> pumpPanel(
    WidgetTester tester, {
    RideRecorder? recorderOverride,
    String bikeId = 'bike-1',
  }) async {
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        rideRecorderProvider.overrideWithValue(
          recorderOverride ?? recorder(),
        ),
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

  /// Taps a button and settles across async zones: the tap dispatches
  /// in the fake zone while the recorder's drift writes complete in
  /// the real zone (same shape as the document entry tapSave).
  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump();
  }

  testWidgets('idle shows Start; tap starts and shows recording',
      (tester) async {
    Future<T?> inRealZone<T>(Future<T> Function() action) =>
        tester.runAsync(action);
    await pumpPanel(tester);

    expect(find.text('Start ride'), findsOneWidget);
    await tapAndSettle(tester, find.text('Start ride'));

    expect(tasks.calls, contains('start'));
    expect(find.text('Stop ride'), findsOneWidget);
    expect(find.textContaining('Recording this bike'), findsOneWidget);
    expect(
      await inRealZone(() => rides.getActiveRide()).then((r) => r?.bikeId),
      'bike-1',
    );
  });

  testWidgets('start failure stays non-recording with truthful error',
      (tester) async {
    probe.services = false;
    await pumpPanel(tester);

    await tapAndSettle(tester, find.text('Start ride'));

    expect(find.text('Turn on device location (GPS).'), findsOneWidget);
    expect(find.text('Start ride'), findsOneWidget);
    expect(find.text('Stop ride'), findsNothing);
    expect(await db.select(db.rides).get(), isEmpty);
    expect(tasks.calls, isNot(contains('start')));
  });

  testWidgets('stop finalizes and returns to idle', (tester) async {
    await pumpPanel(tester);
    await tapAndSettle(tester, find.text('Start ride'));
    await tapAndSettle(tester, find.text('Stop ride'));

    // Zero points persisted: Stop asks first (R2), then finalizes.
    expect(find.text('No GPS points yet'), findsOneWidget);
    await tapAndSettle(tester, find.text('Stop anyway'));

    expect(tasks.calls, contains('stop'));
    expect(find.text('Start ride'), findsOneWidget);
    final rows = await db.select(db.rides).get();
    expect(rows.single.status, rideStatusFinalized);
    // T-403 finalization enqueued exactly two pushes: the finalized
    // ride plus the coalesced rider-metrics entry. Raw state preserved
    // locally; nothing else happened.
    final queue = await db.select(db.syncQueueEntries).get();
    expect(queue.map((e) => e.entityType).toList()..sort(), [
      'ride',
      'rider_metrics',
    ]);
    final rideEntry = queue.firstWhere((e) => e.entityType == 'ride');
    expect(rideEntry.entityId, rows.single.id);
    expect(rideEntry.parentPath, 'users/uid-1/bikes/bike-1');
    expect(rideEntry.operation, 'create');
  });

  testWidgets('stop failure is surfaced, recording claimed nowhere',
      (tester) async {
    await pumpPanel(
      tester,
      recorderOverride: StopThrowingRecorder(
        rides: rides,
        probe: probe,
        tasks: tasks,
      ),
    );
    await tapAndSettle(tester, find.text('Start ride'));
    expect(find.text('Stop ride'), findsOneWidget);

    // Zero points: the empty-stop dialog comes before the failing stop.
    await tapAndSettle(tester, find.text('Stop ride'));
    expect(find.text('No GPS points yet'), findsOneWidget);
    await tapAndSettle(tester, find.text('Stop anyway'));

    expect(
      find.text('Could not stop recording. Please try again.'),
      findsOneWidget,
    );
    // Still recording in truth: the button remains, no finalize claim.
    expect(find.text('Stop ride'), findsOneWidget);
    expect(
      await tester.runAsync(() => rides.getActiveRide()),
      isNotNull,
    );
  });

  testWidgets('no live speed, distance, timer, or map is introduced',
      (tester) async {
    await pumpPanel(tester);
    await tapAndSettle(tester, find.text('Start ride'));

    expect(find.textContaining('km/h'), findsNothing);
    expect(find.textContaining('Speed'), findsNothing);
    expect(find.textContaining('Distance'), findsNothing);
    expect(find.textContaining('Timer'), findsNothing);
    // Exactly one action button: nothing else to tap.
    expect(find.byType(ElevatedButton), findsOneWidget);
  });

  testWidgets('UI follows the database, not a cached flag', (tester) async {
    await pumpPanel(tester);
    await tapAndSettle(tester, find.text('Start ride'));
    expect(find.text('Stop ride'), findsOneWidget);

    // External change behind the panel's back (no button involved).
    final active =
        (await tester.runAsync(() => rides.getActiveRide()))!;
    await tester.runAsync(() => rides.stopRide(active.id, ownerUid: 'uid-1'));
    container.invalidate(activeRideProvider);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump();

    expect(find.text('Start ride'), findsOneWidget);
    expect(find.text('Stop ride'), findsNothing);
  });

  testWidgets('a ride on another bike still offers Stop', (tester) async {
    await tester.runAsync(() => rides.startRide(bikeId: 'bike-2'));
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        rideRecorderProvider.overrideWithValue(recorder()),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: RideRecordingPanel(bikeId: 'bike-1', uid: 'uid-1')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('another bike'), findsOneWidget);
    await tapAndSettle(tester, find.text('Stop ride'));
    // Zero points: the empty-stop dialog intercepts first (R2).
    expect(find.text('No GPS points yet'), findsOneWidget);
    await tapAndSettle(tester, find.text('Stop anyway'));
    expect(find.text('Start ride'), findsOneWidget);
  });

  group('recording health (R1–R3)', () {
    testWidgets('recording shows waiting state, service, and guidance',
        (tester) async {
      await pumpPanel(tester);
      await tapAndSettle(tester, find.text('Start ride'));
      // The service-state future is created on first watch; settle past
      // its completion frame before asserting.
      await tester.pumpAndSettle();

      expect(find.text('Stop ride'), findsOneWidget);
      // Zero persisted points: waiting, never healthy.
      expect(find.text('Waiting for GPS points…'), findsOneWidget);
      expect(find.textContaining('GPS point recorded'), findsNothing);
      // Service state stated separately from points.
      expect(
        find.text('Recording service: running.'),
        findsOneWidget,
      );
      // R3 checklist, without claiming the notification proves health.
      expect(
        find.textContaining('notification alone does not prove'),
        findsOneWidget,
      );
    });

    testWidgets('dead service reads as not-running, never healthy',
        (tester) async {
      tasks.failStart = true;
      await pumpPanel(tester);

      // First tap: the service refuses, the row is left recording.
      await tapAndSettle(tester, find.text('Start ride'));
      expect(
        find.text('Could not start recording. Please try again.'),
        findsOneWidget,
      );
      // Second tap: already recording, so the recording branch renders
      // against a dead service.
      await tapAndSettle(tester, find.text('Start ride'));
      expect(find.text('Stop ride'), findsOneWidget);
      expect(
        find.textContaining('Recording service is NOT running'),
        findsOneWidget,
      );
      expect(find.text('Waiting for GPS points…'), findsOneWidget);
      expect(
        find.text('Recording service: running.'),
        findsNothing,
      );
    });

    testWidgets('service provider tracks the task seam', (tester) async {
      await pumpPanel(tester);

      expect(
        await container.read(recordingServiceRunningProvider.future),
        isFalse,
      );
      tasks.running = true;
      container.invalidate(recordingServiceRunningProvider);
      await tester.pump();
      expect(
        await container.read(recordingServiceRunningProvider.future),
        isTrue,
      );
    });

    testWidgets('empty stop asks first; Cancel keeps recording',
        (tester) async {
      await pumpPanel(tester);
      await tapAndSettle(tester, find.text('Start ride'));
      await tapAndSettle(tester, find.text('Stop ride'));

      expect(find.text('No GPS points yet'), findsOneWidget);
      expect(
        find.textContaining('no meaningful track'),
        findsOneWidget,
      );
      await tapAndSettle(tester, find.text('Cancel'));

      expect(find.text('No GPS points yet'), findsNothing);
      expect(find.text('Stop ride'), findsOneWidget);
      expect(
        await tester.runAsync(() => rides.getActiveRide()),
        isNotNull,
      );
    });

    testWidgets('non-empty stop skips the dialog even when stale',
        (tester) async {
      await pumpPanel(tester);
      await tapAndSettle(tester, find.text('Start ride'));

      // A point lands without any provider invalidation, so the watched
      // snapshot still says zero: the dialog decision must re-read.
      final active =
          (await tester.runAsync(() => rides.getActiveRide()))!;
      await tester.runAsync(
        () => rides.appendPoint(
          rideId: active.id,
          latitude: 12.9716,
          longitude: 77.5946,
          providerTimestamp: DateTime(2026, 10, 12, 12, 20),
        ),
      );
      await tapAndSettle(tester, find.text('Stop ride'));

      expect(find.text('No GPS points yet'), findsNothing);
      expect(find.text('Start ride'), findsOneWidget);
      final rows = await db.select(db.rides).get();
      expect(rows.single.status, rideStatusFinalized);
    });

    testWidgets('persisted points flip waiting to counted', (tester) async {
      await pumpPanel(tester);
      await tapAndSettle(tester, find.text('Start ride'));
      expect(find.text('Waiting for GPS points…'), findsOneWidget);

      final active =
          (await tester.runAsync(() => rides.getActiveRide()))!;
      await tester.runAsync(
        () => rides.appendPoint(
          rideId: active.id,
          latitude: 12.9716,
          longitude: 77.5946,
          providerTimestamp: DateTime(2026, 10, 12, 12, 20),
        ),
      );
      // Production invalidates here from the fix-delivery callback; the
      // test performs the same invalidation explicitly.
      container.invalidate(activeRideProvider);
      await tester.pumpAndSettle();

      expect(find.text('Waiting for GPS points…'), findsNothing);
      expect(find.text('1 GPS point recorded.'), findsOneWidget);
    });
  });
}
