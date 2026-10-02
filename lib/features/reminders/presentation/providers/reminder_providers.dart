// T-315 — reminder providers: scheduler, settings, permission state.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_provider.dart';
import '../../data/notification_port.dart';
import '../../data/plugin_adapter.dart';
import '../../data/reminder_scheduler.dart';
import '../../data/reminder_settings_repository.dart';

/// Test seam: override with a recording fake port in tests.
final reminderNotificationPortProvider = Provider<ReminderNotificationPort>((
  ref,
) {
  return PluginReminderNotifications();
});

final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) {
  return ReminderScheduler(
    db: ref.watch(appDatabaseProvider),
    port: ref.watch(reminderNotificationPortProvider),
  );
});

final reminderSettingsRepositoryProvider =
    Provider<ReminderSettingsRepository>((ref) {
      return ReminderSettingsRepository(ref.watch(appDatabaseProvider));
    });

/// Current settings for one owner (defaults when never saved).
/// autoDispose: re-reads fresh on each listen; writes go through the
/// repository + explicit invalidation by the settings screen.
final reminderSettingsProvider =
    FutureProvider.autoDispose.family<ReminderSettingsValue, String>((
      ref,
      ownerUid,
    ) {
      return ref.watch(reminderSettingsRepositoryProvider).load(ownerUid);
    });

/// Platform permission state for scheduling. Screens show guidance
/// when notifications or exact alarms are denied.
final reminderPermissionProvider =
    FutureProvider.autoDispose<ReminderPermission>((ref) {
      return ref.watch(reminderNotificationPortProvider).permissionState();
    });
