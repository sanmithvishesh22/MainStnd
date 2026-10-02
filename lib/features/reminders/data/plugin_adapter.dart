// T-315 — production notification port over flutter_local_notifications.
//
// Android-only (the ticket/demo scope has no iOS scheduling). Wraps the
// plugin so the scheduling engine never touches it directly. Timezone
// comes from the device (flutter_timezone); scheduling uses
// tz-aware dates, never naïve DateTimes.

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'notification_port.dart';

/// Android notification channel for all MainStnd reminders.
const String reminderChannelId = 'mainstnd_reminders';
const String reminderChannelName = 'Reminders';
const String reminderChannelDescription =
    'Service, document, and coverage reminders.';

class PluginReminderNotifications implements ReminderNotificationPort {
  PluginReminderNotifications({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  @visibleForTesting
  static bool timezoneInitialized = false;

  /// Device-local timezone init, once per process (including headless).
  /// Falls back to UTC only if the device zone name is unreadable —
  /// scheduling still works, just without DST/offset correctness.
  static Future<void> initTimezone() async {
    if (timezoneInitialized) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }
    timezoneInitialized = true;
  }

  @override
  Future<void> init() async {
    if (_initialized) return;
    await initTimezone();
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@drawable/ic_notification'),
    );
    await _plugin.initialize(settings: settings);
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        reminderChannelId,
        reminderChannelName,
        description: reminderChannelDescription,
        importance: Importance.high,
      ),
    );
    _initialized = true;
  }

  @override
  Future<ReminderPermission> permissionState() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) {
      return const ReminderPermission(
        notificationsGranted: true,
        exactAlarmsGranted: true,
      );
    }
    var notifications = true;
    try {
      // Null on pre-33 (no runtime permission exists) — treated granted.
      // This only READS state; requesting lives in requestPermissions().
      notifications = await android.areNotificationsEnabled() ?? true;
    } catch (_) {
      notifications = true;
    }
    var exact = true;
    try {
      exact = await android.canScheduleExactNotifications() ?? true;
    } catch (_) {
      exact = true;
    }
    return ReminderPermission(
      notificationsGranted: notifications,
      exactAlarmsGranted: exact,
    );
  }

  @override
  Future<bool> requestPermissions() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return true;
    try {
      return await android.requestNotificationsPermission() ?? true;
    } catch (_) {
      return true;
    }
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime fireAt,
    required bool exact,
  }) async {
    await init();
    final when = tz.TZDateTime.from(fireAt, tz.local);
    // T-315 overdue race: `fireAt` is frozen upstream while async init
    // and channel work run, so by validation time it is already past —
    // and the plugin strictly rejects non-future dates ("Must be a date
    // in the future"). Clamp late immediates to now + 1 s at the last
    // moment, in this same tz representation. Future items pass through
    // untouched, so no timing semantics change: immediate still means
    // ASAP, and this single choke point covers both reconcile and boot
    // restoration.
    final nowLocal = tz.TZDateTime.now(tz.local);
    final fireTime = when.isAfter(nowLocal)
        ? when
        : nowLocal.add(const Duration(seconds: 1));
    await _plugin.zonedSchedule(
      id: id,
      scheduledDate: fireTime,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          reminderChannelId,
          reminderChannelName,
          channelDescription: reminderChannelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexact,
      title: title,
      body: body,
    );
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<List<PendingReminder>> pending() async {
    final items = await _plugin.pendingNotificationRequests();
    return [
      for (final item in items)
        PendingReminder(id: item.id, title: item.title ?? ''),
    ];
  }
}
