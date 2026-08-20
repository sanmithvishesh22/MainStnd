// ---------------------------------------------------------------------------
// MainStnd — GPS Reliability Spike, Android half (Part 3, Task 2)
//
// Purpose: minimal foreground-service prototype that logs timestamped
// location pings while the app is backgrounded, to test whether pings
// keep arriving under real OEM battery management (Xiaomi/Oppo/Vivo).
// This is a throwaway spike, not the real Module 1 ride-tracking logic.
//
// SETUP BEFORE RUNNING:
//
// 1. pubspec.yaml — add (already have this from earlier setup):
//      flutter_foreground_task: ^8.0.0   # resolved to 8.17.0 in this project
//      geolocator: ^13.0.0               # resolved to 13.0.4
//      permission_handler: ^12.0.0       # resolved to 12.0.3
//      shared_preferences: ^2.5.5        # for persisting the ping log —
//        already a transitive dep in this project, promote to direct
//
// 2. android/app/src/main/AndroidManifest.xml — inside <manifest>, above
//    <application>:
//
//      <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
//      <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
//      <uses-permission android:name="android.permission.ACCESS_BACKGROUND_LOCATION"/>
//      <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
//      <uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
//      <uses-permission android:name="android.permission.WAKE_LOCK"/>
//      <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
//
//    Inside <application>, declare the plugin's service (do not rename it):
//
//      <service
//          android:name="com.pravera.flutter_foreground_task.service.ForegroundService"
//          android:foregroundServiceType="location"
//          android:exported="false" />
//
//    NOTE on ACCESS_BACKGROUND_LOCATION: on Android 11+ the system permission
//    dialog no longer offers "Allow all the time" as an inline option — the
//    user has to be sent to Settings for it. permission_handler's
//    Permission.locationAlways.request() handles the redirect, but expect
//    to see this as a real UX friction point during hardware testing, not
//    just a permissions checkbox.
//
// 3. This spike deliberately does NOT set android:stopWithTask="true" on the
//    service — a ride tracker needs to keep running if the user swipes the
//    app away mid-ride, which is exactly the scenario worth stress-testing.
// ---------------------------------------------------------------------------

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Pings are persisted to SharedPreferences, not just held in widget state.
// Reason: if Android recreates the Activity while backgrounded (common,
// and separate from whether the foreground SERVICE itself survives), an
// in-memory-only log resets to blank on reopen — making it impossible to
// tell "service survived, UI just reset" apart from "service actually
// died." Persisting removes that ambiguity.
const String _prefsLogKey = 'gps_spike_log';
const int _maxPersistedEntries = 300;

// ---------------------------------------------------------------------------
// Task handler — runs in a background isolate managed by the plugin.
// Every ping gets timestamped and pushed back to the main isolate via
// FlutterForegroundTask.sendDataToMain(), so the UI can show a running log
// without touching disk/DB — keep this spike dumb on purpose.
// ---------------------------------------------------------------------------

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(GpsSpikeTaskHandler());
}

class GpsSpikeTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    // Nothing to set up on start for this spike — logging happens per-ping
    // in onRepeatEvent below. (starter tells you developer- vs system-
    // initiated, e.g. after a reboot — not used here but worth knowing
    // about for the real Module 1 implementation.)
  }

  @override
  void onRepeatEvent(DateTime timestamp) async {
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      final pingText = '${timestamp.toIso8601String()} — '
          '${position.latitude.toStringAsFixed(5)}, '
          '${position.longitude.toStringAsFixed(5)} '
          '(±${position.accuracy.toStringAsFixed(0)}m, '
          '${position.speed.toStringAsFixed(1)}m/s)';

      // Keep the persistent notification itself informative — this is the
      // thing the user (and OEM battery managers) actually see.
      FlutterForegroundTask.updateService(
        notificationTitle: 'MainStnd — GPS spike running',
        notificationText: pingText,
      );

      await _persistLogEntry(pingText);
      FlutterForegroundTask.sendDataToMain(pingText);
    } catch (e) {
      final errorText = 'ERROR at ${timestamp.toIso8601String()}: $e';
      await _persistLogEntry(errorText);
      FlutterForegroundTask.sendDataToMain(errorText);
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp) async {
    final destroyText = 'SERVICE DESTROYED at ${timestamp.toIso8601String()} '
        '— this is the failure mode to document per-OEM';
    // This is the one entry most worth getting onto disk reliably, since
    // it's the actual signal the spike exists to catch — but note that
    // onDestroy isn't guaranteed to run at all if the OEM kills the
    // process outright rather than stopping the service cleanly. Absence
    // of this line is itself informative, not just "logging failed."
    await _persistLogEntry(destroyText);
    FlutterForegroundTask.sendDataToMain(destroyText);
  }

  Future<void> _persistLogEntry(String entry) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getStringList(_prefsLogKey) ?? [];
    existing.insert(0, entry);
    if (existing.length > _maxPersistedEntries) {
      existing.removeRange(_maxPersistedEntries, existing.length);
    }
    await prefs.setStringList(_prefsLogKey, existing);
  }

  @override
  void onNotificationPressed() {
    FlutterForegroundTask.launchApp();
  }
}

// ---------------------------------------------------------------------------
// UI — start/stop the service, show the running ping log so you can see
// live (screen on) and check later (screen off / app backgrounded / app
// swiped away) whether pings kept coming.
// ---------------------------------------------------------------------------

class GpsSpikeScreen extends StatefulWidget {
  const GpsSpikeScreen({super.key});

  @override
  State<GpsSpikeScreen> createState() => _GpsSpikeScreenState();
}

class _GpsSpikeScreenState extends State<GpsSpikeScreen> {
  final List<String> _log = [];
  bool _isRunning = false;

  @override
  void initState() {
    super.initState();
    _initForegroundTask();
    FlutterForegroundTask.addTaskDataCallback(_onReceiveTaskData);
    _loadPersistedLog();
  }

  Future<void> _loadPersistedLog() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_prefsLogKey) ?? [];
    if (saved.isNotEmpty) {
      setState(() => _log.addAll(saved));
    }
  }

  Future<void> _clearLog() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsLogKey);
    setState(() => _log.clear());
  }

  @override
  void dispose() {
    FlutterForegroundTask.removeTaskDataCallback(_onReceiveTaskData);
    super.dispose();
  }

  void _onReceiveTaskData(Object data) {
    if (data is String) {
      setState(() {
        _log.insert(0, data);
        if (_log.length > 200) _log.removeLast(); // don't grow forever
      });
    }
  }

  void _initForegroundTask() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'gps_spike_channel',
        channelName: 'GPS Reliability Spike',
        channelDescription: 'Logs location pings to test background reliability',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(15000), // every 15s
        autoRunOnBoot: false, // spike only — don't survive reboot yet
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }

  Future<bool> _requestPermissions() async {
    final notificationPermission =
        await FlutterForegroundTask.checkNotificationPermission();
    if (notificationPermission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }

    final fineLocation = await Permission.locationWhenInUse.request();
    if (!fineLocation.isGranted) return false;

    // Android 11+ requires the "Allow all the time" redirect for this.
    final backgroundLocation = await Permission.locationAlways.request();
    if (!backgroundLocation.isGranted) {
      setState(() => _log.insert(
          0, 'WARNING: background location not granted — expect pings to stop when backgrounded'));
    }

    if (await FlutterForegroundTask.isIgnoringBatteryOptimizations == false) {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }

    return true;
  }

  Future<void> _startService() async {
    final granted = await _requestPermissions();
    if (!granted) {
      setState(() => _log.insert(0, 'Permissions not granted — cannot start'));
      return;
    }

    final result = await FlutterForegroundTask.startService(
      notificationTitle: 'MainStnd — GPS spike running',
      notificationText: 'Starting...',
      callback: startCallback,
    );

    setState(() {
      _isRunning = result is ServiceRequestSuccess;
      _log.insert(0, 'Service start requested: $result');
    });
  }

  Future<void> _stopService() async {
    final result = await FlutterForegroundTask.stopService();
    setState(() {
      _isRunning = result is ServiceRequestSuccess ? false : _isRunning;
      _log.insert(0, 'Service stop requested: $result');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GPS Reliability Spike'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Clear log (start of a fresh test run)',
            onPressed: _isRunning ? null : _clearLog,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: ElevatedButton(
              onPressed: _isRunning ? _stopService : _startService,
              child: Text(_isRunning ? 'Stop tracking' : 'Start tracking'),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12.0),
            child: Text(
              'Start this, then background the app / lock the screen / '
              'swipe it away, wait a few minutes, and come back to see '
              'whether pings kept arriving.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          const Divider(),
          Expanded(
            child: ListView.builder(
              itemCount: _log.length,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Text(
                  _log[index],
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: _log[index].startsWith('ERROR') ||
                            _log[index].startsWith('SERVICE DESTROYED')
                        ? Colors.red
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}