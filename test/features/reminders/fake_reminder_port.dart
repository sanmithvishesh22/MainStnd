// T-315 — recording fake for ReminderNotificationPort.
//
// Unit tests inject this instead of the Android plugin: every schedule /
// cancel is recorded in memory, failures and permission state are scripted
// per test. No platform channels, no timezones, no Android APIs.

import 'package:mainstnd/features/reminders/data/notification_port.dart';

class ScheduledCall {
  const ScheduledCall({
    required this.id,
    required this.title,
    required this.body,
    required this.fireAt,
    required this.exact,
  });

  final int id;
  final String title;
  final String body;
  final DateTime fireAt;
  final bool exact;
}

class FakeReminderPort implements ReminderNotificationPort {
  ReminderPermission permission = const ReminderPermission(
    notificationsGranted: true,
    exactAlarmsGranted: true,
  );

  /// When true, requestPermissions() flips the permission to granted.
  bool grantOnRequest = true;

  /// Int ids that throw on schedule (cleared by the test to simulate
  /// recovery before the next reconciliation).
  final Set<int> failScheduleIds = {};

  /// Int ids that throw on cancel.
  final Set<int> failCancelIds = {};

  final List<ScheduledCall> scheduled = [];
  final List<int> cancelled = [];
  var cancelAllCalls = 0;

  @override
  Future<void> init() async {}

  @override
  Future<ReminderPermission> permissionState() async => permission;

  @override
  Future<bool> requestPermissions() async {
    if (grantOnRequest) {
      permission = const ReminderPermission(
        notificationsGranted: true,
        exactAlarmsGranted: true,
      );
      return true;
    }
    return false;
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime fireAt,
    required bool exact,
  }) async {
    // Mirrors the production plugin's strict-future invariant
    // (flutter_local_notifications rejects non-future scheduledDate
    // with "Must be a date in the future"). Validation runs first,
    // like the plugin's Dart-side check ahead of any transport work,
    // so scripted transport failures below only apply to future dates.
    if (!fireAt.isAfter(DateTime.now())) {
      throw ArgumentError.value(
        fireAt,
        'fireAt',
        'Must be a date in the future',
      );
    }
    if (failScheduleIds.contains(id)) {
      throw Exception('fake schedule failure for $id');
    }
    scheduled.add(
      ScheduledCall(
        id: id,
        title: title,
        body: body,
        fireAt: fireAt,
        exact: exact,
      ),
    );
  }

  @override
  Future<void> cancel(int id) async {
    if (failCancelIds.contains(id)) {
      throw Exception('fake cancel failure for $id');
    }
    cancelled.add(id);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
  }

  @override
  Future<List<PendingReminder>> pending() async => [
    for (final call in scheduled)
      PendingReminder(id: call.id, title: call.title),
  ];
}
