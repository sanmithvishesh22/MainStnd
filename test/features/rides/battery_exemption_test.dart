// T-407 — battery-exemption advisory tests.
//
// Fake probe behind the production seam; real providers and panel
// over in-memory Drift. Proves the advisory contract: visible only
// when unexempt, opens Settings on tap, survives failures silently,
// and never blocks recording.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/rides/data/battery_exemption.dart';
import 'package:mainstnd/features/rides/data/ride_recorder.dart';
import 'package:mainstnd/features/rides/data/ride_repository.dart';
import 'package:mainstnd/features/rides/presentation/providers/ride_providers.dart';
import 'package:mainstnd/features/rides/presentation/screens/ride_recording_panel.dart';

import 'fake_recording.dart';

class FakeBatteryProbe implements BatteryExemptionProbe {
  var granted = true;
  var failCheck = false;
  var openCalled = false;
  var failOpen = false;

  @override
  Future<bool> isExemptionGranted() async {
    if (failCheck) throw StateError('unreadable');
    return granted;
  }

  @override
  Future<void> openExemptionSettings() async {
    openCalled = true;
    if (failOpen) throw StateError('no settings');
  }
}

void main() {
  late AppDatabase db;
  late RideRepository rides;
  late FakeProbe probe;
  late FakeTasks tasks;
  late FakeBatteryProbe battery;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    rides = RideRepository(db);
    probe = FakeProbe();
    tasks = FakeTasks();
    battery = FakeBatteryProbe();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        rideRecorderProvider.overrideWithValue(
          RideRecorder(rides: rides, probe: probe, tasks: tasks),
        ),
        batteryExemptionProbeProvider.overrideWithValue(battery),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> pumpPanel(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: RideRecordingPanel(bikeId: 'bike-1', uid: 'uid-1')),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('production probe is the default behind the seam', () {
    final probe = PluginBatteryExemption();
    expect(probe, isA<BatteryExemptionProbe>());
  });

  testWidgets('exempt app shows no advisory', (tester) async {
    battery.granted = true;
    await pumpPanel(tester);

    expect(find.text(batteryExemptionTitle), findsNothing);
    expect(find.text(batteryExemptionAction), findsNothing);
    expect(find.text('Start ride'), findsOneWidget);
  });

  testWidgets('unexempt app shows guidance but Start stays available',
      (tester) async {
    battery.granted = false;
    await pumpPanel(tester);

    expect(find.text(batteryExemptionTitle), findsOneWidget);
    expect(find.text(batteryExemptionBody), findsOneWidget);
    expect(find.text(batteryExemptionAction), findsOneWidget);
    // Advisory never blocks recording: the Start path is intact.
    expect(find.text('Start ride'), findsOneWidget);
  });

  testWidgets('advisory action opens battery settings', (tester) async {
    battery.granted = false;
    await pumpPanel(tester);

    await tester.tap(find.text(batteryExemptionAction));
    await tester.pumpAndSettle();

    expect(battery.openCalled, isTrue);
    // Still honest afterwards: exemption state unchanged.
    expect(find.text(batteryExemptionTitle), findsOneWidget);
  });

  testWidgets('failed settings jump stays silent, advisory remains',
      (tester) async {
    battery.granted = false;
    battery.failOpen = true;
    await pumpPanel(tester);

    await tester.tap(find.text(batteryExemptionAction));
    await tester.pumpAndSettle();

    expect(battery.openCalled, isTrue);
    expect(find.text(batteryExemptionTitle), findsOneWidget);
    expect(find.text('Start ride'), findsOneWidget);
  });

  testWidgets('unreadable exemption state shows no advisory', (tester) async {
    battery.failCheck = true;
    await pumpPanel(tester);

    expect(find.text(batteryExemptionTitle), findsNothing);
    expect(find.text('Start ride'), findsOneWidget);
  });
}
