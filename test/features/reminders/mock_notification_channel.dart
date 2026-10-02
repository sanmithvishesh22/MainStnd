// T-315 overdue regression — mocked OS edge for the real plugin stack.
//
// Installs a method-channel mock for the notification plugin's native
// side ('dexterous.com/flutter/local_notifications') so tests run the
// REAL production code end to end: scheduler → real adapter → real
// plugin Dart (including its strict-future validation, the exact check
// that threw on-device) → recorded channel calls. No platform code
// executes; no validation is reimplemented here.

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// One intercepted zonedSchedule call, with the scheduled instant
/// parsed back from the ISO string the plugin sends over the channel.
class ZonedCall {
  const ZonedCall({
    required this.id,
    required this.fireAt,
    required this.title,
  });

  final int id;
  final DateTime fireAt;
  final String title;
}

/// OS-edge recorder. Install in setUp, uninstall in tearDown; each
/// test file using the real adapter needs exactly one instance.
class MockNotificationOs {
  static const channelName = 'dexterous.com/flutter/local_notifications';

  final List<ZonedCall> zoned = [];
  final List<int> cancelled = [];

  void install() {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Route the real plugin Dart through the MethodChannel edge whose
    // calls are recorded below. Registering the Android implementation
    // makes the app-facing plugin resolve it (as on-device); the
    // platform code then runs its genuine validation ("Must be a date
    // in the future") ahead of the mocked native side.
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel(channelName),
          (call) async {
            switch (call.method) {
              case 'initialize':
              case 'areNotificationsEnabled':
              case 'canScheduleExactNotifications':
              case 'requestNotificationsPermission':
                return true;
              case 'createNotificationChannel':
              case 'cancelAll':
                return null;
              case 'zonedSchedule':
                final args = Map<String, Object?>.from(
                  call.arguments as Map,
                );
                zoned.add(
                  ZonedCall(
                    id: args['id'] as int,
                    fireAt: DateTime.parse(
                      args['scheduledDateTimeISO8601'] as String,
                    ),
                    title: (args['title'] as String?) ?? '',
                  ),
                );
                return null;
              case 'cancel':
                final args = call.arguments;
                cancelled.add(
                  args is Map ? args['id'] as int : args as int,
                );
                return null;
              case 'pendingNotificationRequests':
                return <Map<String, Object?>>[];
            }
            return null;
          },
        );
  }

  void uninstall() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel(channelName), null);
  }
}
