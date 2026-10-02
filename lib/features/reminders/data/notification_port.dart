// T-315 — notification port (test seam).
//
// The scheduling engine depends on this abstraction, never on plugin
// calls. Production wraps flutter_local_notifications; tests inject a
// recording fake. No Android APIs here.

/// What the platform reports about notification permission.
class ReminderPermission {
  const ReminderPermission({
    required this.notificationsGranted,
    required this.exactAlarmsGranted,
  });

  /// POST_NOTIFICATIONS (always granted below API 33).
  final bool notificationsGranted;

  /// SCHEDULE_EXACT_ALARM (always granted below API 31). When false,
  /// the adapter falls back to inexact scheduling.
  final bool exactAlarmsGranted;

  bool get canSchedule => notificationsGranted;
}

/// One plugin-side scheduled notification (fire time intentionally
/// absent — the plugin does not report it; the snapshot table owns it).
class PendingReminder {
  const PendingReminder({required this.id, required this.title});

  final int id;
  final String title;
}

/// Test seam over the notification plugin. All methods are safe to
/// call repeatedly; failures throw (the scheduler logs and retries
/// next run — never crashes, never pretends success).
abstract class ReminderNotificationPort {
  /// One-time plugin + channel + timezone init. Idempotent.
  Future<void> init();

  Future<ReminderPermission> permissionState();

  /// Requests POST_NOTIFICATIONS where the platform requires it.
  /// Returns true when notifications may be scheduled afterwards.
  Future<bool> requestPermissions();

  /// Schedules (or replaces, by id) one notification. Past [fireAt]
  /// fires as soon as the platform allows.
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime fireAt,
    required bool exact,
  });

  Future<void> cancel(int id);

  Future<void> cancelAll();

  Future<List<PendingReminder>> pending();
}
