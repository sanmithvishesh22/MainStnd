// T-315 — provider seams.
//
// The permission provider surfaces the platform state the settings UI
// guides on; the scheduler/settings providers build over the injected
// database and the overridable port. Denial must surface as data, never
// as a crash.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/reminders/data/notification_port.dart';
import 'package:mainstnd/features/reminders/presentation/providers/reminder_providers.dart';

import 'fake_reminder_port.dart';

void main() {
  late AppDatabase db;
  late FakeReminderPort port;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    port = FakeReminderPort();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        reminderNotificationPortProvider.overrideWithValue(port),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('granted permission reads as schedulable', () async {
    final permission = await container.read(
      reminderPermissionProvider.future,
    );
    expect(permission.canSchedule, isTrue);
  });

  test('denied permission surfaces as data for UI guidance', () async {
    port.permission = const ReminderPermission(
      notificationsGranted: false,
      exactAlarmsGranted: false,
    );
    container.invalidate(reminderPermissionProvider);

    final permission = await container.read(
      reminderPermissionProvider.future,
    );
    expect(permission.canSchedule, isFalse);
    expect(permission.notificationsGranted, isFalse);
  });

  test('scheduler provider builds over the injected database', () async {
    final scheduler = container.read(reminderSchedulerProvider);
    final result = await scheduler.reconcile('uid-1', []);
    expect(result.failed, isEmpty);
  });
}
