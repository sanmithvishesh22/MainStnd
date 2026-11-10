// Home ride-control tests (Start Ride / Ride Running).
//
// The dashboard control is exercised through the real production seams:
// an in-memory Drift database, the real RideRepository/RideRecorder, fake
// location/task controls, and a fake battery-exemption probe. Recording
// truth is always re-derived from the providers, never from local UI state.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/bikes/bike_repository.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_record.dart';
import 'package:mainstnd/features/maintenance/domain/models/vehicle_document.dart';
import 'package:mainstnd/features/maintenance/domain/reminder_calculator.dart';
import 'package:mainstnd/features/maintenance/domain/warranty_status.dart';
import 'package:mainstnd/features/maintenance/presentation/providers/maintenance_providers.dart';
import 'package:mainstnd/features/rides/data/battery_exemption.dart';
import 'package:mainstnd/features/rides/data/ride_recorder.dart';
import 'package:mainstnd/features/rides/data/ride_repository.dart';
import 'package:mainstnd/features/rides/domain/models/ride.dart';
import 'package:mainstnd/features/rides/presentation/providers/ride_providers.dart';
import 'package:mainstnd/features/rides/presentation/screens/rides_history_screen.dart';
import 'package:mainstnd/home_dashboard_screen.dart';

import 'features/rides/fake_recording.dart';

const _idleRed = Color(0xFFAD0000);
const _recordingGreen = Color(0xFF54EB75);
const _defaultBikeId = 'A';

Bike _bike(String id, [BikeStatus status = BikeStatus.active]) => Bike(
  bikeId: id,
  vehicleId: 'vehicle-$id',
  currentOdometer: 1000,
  registrationNumber: 'REG-$id',
  status: status,
);

class _FakeBatteryProbe implements BatteryExemptionProbe {
  var granted = true;
  var failCheck = false;
  var failOpen = false;
  var checks = 0;
  var opens = 0;

  @override
  Future<bool> isExemptionGranted() async {
    checks++;
    if (failCheck) throw StateError('unreadable');
    return granted;
  }

  @override
  Future<void> openExemptionSettings() async {
    opens++;
    if (failOpen) throw StateError('no settings activity');
  }
}

/// Recorder that counts start calls and can hold the start in flight, so a
/// rapid second tap is observed while the first action is still pending.
class _GatedRecorder extends RideRecorder {
  _GatedRecorder({
    required super.rides,
    required super.probe,
    required super.tasks,
  });

  final gate = Completer<void>();
  var starts = 0;
  String? lastBikeId;

  @override
  Future<Ride> startRecording({required String bikeId}) async {
    starts++;
    lastBikeId = bikeId;
    await gate.future;
    return super.startRecording(bikeId: bikeId);
  }
}

/// Recorder whose stop always fails, to prove the Home control
/// surfaces the failure instead of claiming a finalize that never
/// happened. The service stop is swallowed (as the production recorder
/// does), so the failure comes from the repository path.
class _StopThrowingRecorder extends RideRecorder {
  _StopThrowingRecorder({
    required super.rides,
    required super.probe,
    required super.tasks,
  });

  @override
  Future<Ride> stopRecording(String rideId, {required String ownerUid}) =>
      throw StateError('stop failed');
}

/// Recorder that counts stop calls and can hold the stop in flight, so a
/// rapid second tap is observed while the first stop is still pending.
class _GatedStopRecorder extends RideRecorder {
  _GatedStopRecorder({
    required super.rides,
    required super.probe,
    required super.tasks,
  });

  final gate = Completer<void>();
  var stops = 0;
  String? lastStoppedId;

  @override
  Future<Ride> stopRecording(String rideId, {required String ownerUid}) async {
    stops++;
    lastStoppedId = rideId;
    await gate.future;
    return super.stopRecording(rideId, ownerUid: ownerUid);
  }
}

/// Recorder that always reports the repository's global single-ride clash,
/// exercising the Home error path without creating a second row.
class _ClashingRecorder extends RideRecorder {
  _ClashingRecorder({
    required super.rides,
    required super.probe,
    required super.tasks,
  });

  var starts = 0;

  @override
  Future<Ride> startRecording({required String bikeId}) async {
    starts++;
    throw const RideAlreadyRecordingException('existing-ride');
  }
}

void main() {
  late AppDatabase db;
  late RideRepository rides;
  late FakeProbe probe;
  late FakeTasks tasks;
  late _FakeBatteryProbe battery;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    rides = RideRepository(db);
    probe = FakeProbe();
    tasks = FakeTasks();
    battery = _FakeBatteryProbe();
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  RideRecorder recorder() =>
      RideRecorder(rides: rides, probe: probe, tasks: tasks);

  /// Fixed-frame settle instead of pumpAndSettle: the dashboard wheels
  /// rotate forever. The real-zone delays let Drift/provider futures
  /// complete between frames (same convention as the Rides panel tests).
  Future<void> settle(WidgetTester tester, {int rounds = 8}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitFor(
    WidgetTester tester,
    bool Function() condition, {
    int rounds = 50,
  }) async {
    for (var i = 0; i < rounds && !condition(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump();
    await settle(tester);
  }

  Future<void> pumpDashboard(
    WidgetTester tester, {
    List<Bike>? bikes,
    String? defaultBikeId = _defaultBikeId,
    RideRecorder? recorderOverride,
    List<Override> extraOverrides = const [],
    Widget Function(String bikeId)? ridesTabBuilder,
  }) async {
    final displayedBikes = bikes ?? [_bike('A'), _bike('B')];
    container = ProviderContainer(
      overrides: [
        vehicleDisplayNameProvider.overrideWith((ref, arg) => 'Name-$arg'),
        appDatabaseProvider.overrideWithValue(db),
        nextServiceReminderProvider.overrideWith(
          (ref, arg) => const ServiceKnown(null),
        ),
        bikeStreamProvider.overrideWith(
          (ref, key) => Stream.value(
            displayedBikes.firstWhere((b) => b.bikeId == key.bikeId),
          ),
        ),
        serviceRecordsStreamProvider.overrideWith(
          (ref, key) => Stream.value(const <ServiceRecord>[]),
        ),
        documentsStreamProvider.overrideWith(
          (ref, key) => Stream.value(const <VehicleDocument>[]),
        ),
        warrantyStatusProvider.overrideWith(
          (ref, key) => const WarrantyInfo(
            status: WarrantyStatus(
              coverage: WarrantyCoverage.unknown,
              missedServiceRisk: false,
            ),
          ),
        ),
        rideRecorderProvider.overrideWithValue(recorderOverride ?? recorder()),
        batteryExemptionProbeProvider.overrideWithValue(battery),
        ...extraOverrides,
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: HomeDashboardScreen(
              uid: 'uid-1',
              bikes: displayedBikes,
              defaultBikeId: defaultBikeId,
              updateDefaultBikeId: (_) async {},
              signingOut: false,
              signOutRefusal: null,
              onSignOut: () {},
              ridesTabBuilder: ridesTabBuilder,
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  ElevatedButton rideButton(WidgetTester tester, String label) =>
      tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, label));

  Color? buttonColor(ElevatedButton button) =>
      button.style?.backgroundColor?.resolve(<WidgetState>{});

  testWidgets('idle shows a red Start Ride button', (tester) async {
    await pumpDashboard(tester);

    expect(find.text('Start Ride'), findsOneWidget);
    expect(buttonColor(rideButton(tester, 'Start Ride')), _idleRed);
  });

  testWidgets('default bike with running service shows green Ride Running', (
    tester,
  ) async {
    await tester.runAsync(() => rides.startRide(bikeId: _defaultBikeId));
    tasks.running = true;
    await pumpDashboard(tester);

    expect(find.text('Ride Running'), findsOneWidget);
    expect(find.text('Start Ride'), findsNothing);
    expect(buttonColor(rideButton(tester, 'Ride Running')), _recordingGreen);

    // Tapping the running state never creates or restarts a ride.
    await tester.tap(find.text('Ride Running'));
    await settle(tester);
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, hasLength(1));
    expect(tasks.calls.where((call) => call == 'start'), isEmpty);
  });

  testWidgets('another bike recording prevents starting and explains it', (
    tester,
  ) async {
    await tester.runAsync(() => rides.startRide(bikeId: 'B'));
    tasks.running = true;
    await pumpDashboard(tester);

    expect(find.text('Another bike is recording'), findsOneWidget);
    expect(find.text('Start Ride'), findsNothing);
    expect(
      find.textContaining('Only one ride records at a time'),
      findsOneWidget,
    );

    await tester.tap(find.text('Another bike is recording'));
    await settle(tester);
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, hasLength(1));
    expect(rows!.single.bikeId, 'B');
    expect(tasks.calls, isEmpty);
  });

  testWidgets('active ride with stopped service never shows healthy green', (
    tester,
  ) async {
    await tester.runAsync(() => rides.startRide(bikeId: _defaultBikeId));
    tasks.running = false;
    await pumpDashboard(tester);

    expect(find.text('Ride Running'), findsNothing);
    expect(find.text('Ride not running'), findsOneWidget);
    expect(
      find.textContaining('recording service is not running'),
      findsOneWidget,
    );
    expect(buttonColor(rideButton(tester, 'Ride not running')), _idleRed);
    expect(find.text('Start Ride'), findsNothing);
    expect(tasks.calls.where((call) => call == 'start'), isEmpty);
  });

  testWidgets('loading active-ride provider never falsely shows green', (
    tester,
  ) async {
    final pending = Completer<Ride?>();
    await pumpDashboard(
      tester,
      extraOverrides: [
        activeRideProvider.overrideWith((ref) => pending.future),
      ],
    );

    expect(find.text('Checking ride…'), findsOneWidget);
    expect(find.text('Ride Running'), findsNothing);
    expect(find.text('Start Ride'), findsNothing);
  });

  testWidgets('active-ride provider error never falsely shows green', (
    tester,
  ) async {
    await pumpDashboard(
      tester,
      extraOverrides: [
        activeRideProvider.overrideWith(
          (ref) => Future<Ride?>.error(StateError('database unavailable')),
        ),
      ],
    );

    expect(find.text('Ride unavailable'), findsOneWidget);
    expect(find.text('Ride Running'), findsNothing);
    expect(find.text('Start Ride'), findsNothing);
  });

  testWidgets('first Start tap without exemption shows the dialog only', (
    tester,
  ) async {
    battery.granted = false;
    await pumpDashboard(tester);

    await tapAndSettle(tester, find.text('Start Ride'));

    expect(find.text(batteryExemptionTitle), findsOneWidget);
    expect(find.text(batteryExemptionBody), findsOneWidget);
    expect(find.text(batteryExemptionAction), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(battery.checks, 1);
    expect(battery.opens, 0);
    expect(tasks.calls, isEmpty);
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, isEmpty);
  });

  testWidgets('cancelling the exemption dialog never starts recording', (
    tester,
  ) async {
    battery.granted = false;
    await pumpDashboard(tester);

    await tapAndSettle(tester, find.text('Start Ride'));
    await tapAndSettle(tester, find.text('Cancel'));

    expect(find.text(batteryExemptionTitle), findsNothing);
    expect(find.text('Start Ride'), findsOneWidget);
    expect(tasks.calls, isEmpty);
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, isEmpty);
  });

  testWidgets('settings action invokes the probe and never starts recording', (
    tester,
  ) async {
    battery.granted = false;
    await pumpDashboard(tester);

    await tapAndSettle(tester, find.text('Start Ride'));
    await tapAndSettle(tester, find.text(batteryExemptionAction));

    expect(battery.opens, 1);
    expect(tasks.calls, isEmpty);
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, isEmpty);
  });

  testWidgets('returning from settings does not automatically start', (
    tester,
  ) async {
    battery.granted = false;
    await pumpDashboard(tester);

    await tapAndSettle(tester, find.text('Start Ride'));
    await tapAndSettle(tester, find.text(batteryExemptionAction));

    // Settings was opened, but the exemption result is unchanged. A
    // lifecycle resume must not start anything: only another explicit tap
    // may re-check and proceed.
    battery.granted = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);

    expect(find.text('Start Ride'), findsOneWidget);
    expect(find.text(batteryExemptionTitle), findsNothing);
    expect(tasks.calls, isEmpty);
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, isEmpty);
  });

  testWidgets('failing settings navigation is handled without a crash', (
    tester,
  ) async {
    battery
      ..granted = false
      ..failOpen = true;
    await pumpDashboard(tester);

    await tapAndSettle(tester, find.text('Start Ride'));
    await tapAndSettle(tester, find.text(batteryExemptionAction));

    expect(battery.opens, 1);
    expect(
      find.textContaining('Could not open battery settings'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    expect(tasks.calls, isEmpty);
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, isEmpty);
  });

  testWidgets('second explicit tap rechecks and starts when exempt', (
    tester,
  ) async {
    battery.granted = false;
    await pumpDashboard(tester);

    await tapAndSettle(tester, find.text('Start Ride'));
    await tapAndSettle(tester, find.text('Cancel'));
    expect(battery.checks, 1);

    battery.granted = true;
    await tapAndSettle(tester, find.text('Start Ride'));

    expect(battery.checks, 2);
    expect(tasks.calls, contains('start'));
    expect(find.text('Ride Running'), findsOneWidget);
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, hasLength(1));
    expect(rows!.single.bikeId, _defaultBikeId);
  });

  testWidgets('missing exemption on the second tap shows the dialog again', (
    tester,
  ) async {
    battery.granted = false;
    await pumpDashboard(tester);

    await tapAndSettle(tester, find.text('Start Ride'));
    await tapAndSettle(tester, find.text('Cancel'));
    await tapAndSettle(tester, find.text('Start Ride'));

    expect(battery.checks, 2);
    expect(find.text(batteryExemptionTitle), findsOneWidget);
    expect(tasks.calls, isEmpty);
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, isEmpty);
  });

  testWidgets('unreadable exemption is treated as missing and never records', (
    tester,
  ) async {
    battery.failCheck = true;
    await pumpDashboard(tester);

    await tapAndSettle(tester, find.text('Start Ride'));

    expect(find.text(batteryExemptionTitle), findsOneWidget);
    expect(tasks.calls, isEmpty);
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, isEmpty);
  });

  testWidgets('start uses defaultBikeId, not the carousel page', (
    tester,
  ) async {
    final gated = _GatedRecorder(rides: rides, probe: probe, tasks: tasks);
    await pumpDashboard(tester, defaultBikeId: 'A', recorderOverride: gated);

    // Browse to B; the dashboard must still start the persisted default A.
    await tester.fling(find.byType(PageView), const Offset(0, -500), 3000);
    await settle(tester);
    expect(find.text('Name-vehicle-B'), findsWidgets);

    await tester.tap(find.text('Start Ride'));
    await tester.pump();
    await waitFor(tester, () => gated.starts == 1);
    gated.gate.complete();
    await settle(tester);

    expect(gated.lastBikeId, 'A');
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, hasLength(1));
    expect(rows!.single.bikeId, 'A');
    expect(find.text('Ride Running'), findsOneWidget);
  });

  testWidgets('successful start invalidates providers and turns green', (
    tester,
  ) async {
    await pumpDashboard(tester);

    await tapAndSettle(tester, find.text('Start Ride'));

    expect(tasks.calls, contains('start'));
    expect(find.text('Ride Running'), findsOneWidget);
    expect(buttonColor(rideButton(tester, 'Ride Running')), _recordingGreen);

    final active = await tester.runAsync(
      () => container.read(activeRideProvider.future),
    );
    final running = await tester.runAsync(
      () => container.read(recordingServiceRunningProvider.future),
    );
    expect(active?.bikeId, _defaultBikeId);
    expect(running, isTrue);
  });

  testWidgets('failed start shows an actionable error and stays red', (
    tester,
  ) async {
    probe.services = false;
    await pumpDashboard(tester);

    await tapAndSettle(tester, find.text('Start Ride'));

    expect(find.text('Turn on device location (GPS).'), findsOneWidget);
    expect(find.text('Ride Running'), findsNothing);
    expect(find.text('Start Ride'), findsOneWidget);
    expect(buttonColor(rideButton(tester, 'Start Ride')), _idleRed);
    expect(tasks.calls, isEmpty);
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, isEmpty);
  });

  testWidgets('duplicate-start exception is surfaced without a second ride', (
    tester,
  ) async {
    final clashing = _ClashingRecorder(
      rides: rides,
      probe: probe,
      tasks: tasks,
    );
    await pumpDashboard(tester, recorderOverride: clashing);

    await tapAndSettle(tester, find.text('Start Ride'));

    expect(clashing.starts, 1);
    expect(find.text('A ride is already recording.'), findsOneWidget);
    expect(find.text('Ride Running'), findsNothing);
    expect(find.text('Start Ride'), findsOneWidget);
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, isEmpty);
  });

  testWidgets('rapid repeated taps cannot initiate concurrent starts', (
    tester,
  ) async {
    final gated = _GatedRecorder(rides: rides, probe: probe, tasks: tasks);
    await pumpDashboard(tester, recorderOverride: gated);

    await tester.tap(find.text('Start Ride'));
    await tester.pump();
    await waitFor(tester, () => gated.starts == 1);
    expect(gated.starts, 1);

    // While the first start is still in flight the button is disabled;
    // the second tap must not reach the recorder.
    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();
    await settle(tester, rounds: 3);
    expect(gated.starts, 1);

    gated.gate.complete();
    await settle(tester);
    expect(gated.starts, 1);
    expect(find.text('Ride Running'), findsOneWidget);
    final rows = await tester.runAsync(() => db.select(db.rides).get());
    expect(rows, hasLength(1));
  });

  testWidgets('Home -> Rides -> Home keeps the recording state', (
    tester,
  ) async {
    await tester.runAsync(() => rides.startRide(bikeId: _defaultBikeId));
    tasks.running = true;
    await pumpDashboard(
      tester,
      ridesTabBuilder: (bikeId) => RidesHistoryScreen(
        bikeId: bikeId,
        uid: 'uid-1',
      ),
    );

    expect(find.text('Ride Running'), findsOneWidget);
    await tapAndSettle(tester, find.text('Name-vehicle-A'));
    await tapAndSettle(tester, find.text('Rides').first);
    expect(find.text('No Recorded Ride Yet'), findsOneWidget);

    await tester.pageBack();
    await settle(tester);

    expect(find.text('Ride Running'), findsOneWidget);
    expect(find.text('Start Ride'), findsNothing);
    final active = await tester.runAsync(() => rides.getActiveRide());
    expect(active?.bikeId, _defaultBikeId);
  });
}
