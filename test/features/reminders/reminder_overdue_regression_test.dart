// T-315 overdue immediate-fire regression tests.
//
// Proves the stale-`now` fix at the adapter boundary through the REAL
// production stack — scheduler → real adapter → real plugin Dart
// (including its strict-future validation, the exact check that threw
// on-device for svc:…:t302-bike-a:1) → mocked OS edge. The fake port
// (strict invariant) covers the scheduler's error paths elsewhere;
// here every schedule goes through production code, so these tests
// fail without the adapter clamp exactly like the device did.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/reminders/data/notification_port.dart';
import 'package:mainstnd/features/reminders/data/plugin_adapter.dart';
import 'package:mainstnd/features/reminders/data/reminder_scheduler.dart';
import 'package:mainstnd/features/reminders/domain/desired_reminder.dart';

import 'fake_reminder_port.dart';
import 'mock_notification_channel.dart';

/// Port decorator that stalls every schedule call, reproducing the
/// on-device gap between the scheduler freezing `now` and the plugin
/// validating it (timezone init, channel round-trips). Delegates to
/// the real adapter, so only the production clamp can save the call.
class SlowPort implements ReminderNotificationPort {
  SlowPort(this.inner);

  final ReminderNotificationPort inner;

  @override
  Future<void> init() => inner.init();

  @override
  Future<ReminderPermission> permissionState() => inner.permissionState();

  @override
  Future<bool> requestPermissions() => inner.requestPermissions();

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime fireAt,
    required bool exact,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return inner.schedule(
      id: id,
      title: title,
      body: body,
      fireAt: fireAt,
      exact: exact,
    );
  }

  @override
  Future<void> cancel(int id) => inner.cancel(id);

  @override
  Future<void> cancelAll() => inner.cancelAll();

  @override
  Future<List<PendingReminder>> pending() => inner.pending();
}

DesiredReminder overdueService({required DateTime now}) =>
    buildServiceDesired(
      uid: 'uid-1',
      bikeId: 'bike-1',
      bikeLabel: 'Test Bike',
      serviceNumber: 1,
      serviceLabel: '1st Service',
      kmRemaining: null,
      daysRemaining: -30,
      isOverdue: true,
      isEstimated: true,
      leadDays: 7,
      now: now,
    )!;

void main() {
  late AppDatabase db;
  late MockNotificationOs os;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    os = MockNotificationOs();
    os.install();
  });

  tearDown(() async {
    os.uninstall();
    await db.close();
  });

  group('fake port strict-future invariant', () {
    test('scheduling a past timestamp throws like the plugin', () async {
      final port = FakeReminderPort();
      await expectLater(
        port.schedule(
          id: 1,
          title: 't',
          body: 'b',
          fireAt: DateTime.now().subtract(const Duration(days: 1)),
          exact: false,
        ),
        throwsArgumentError,
      );
      expect(port.scheduled, isEmpty);
    });

    test('scheduling a future timestamp succeeds', () async {
      final port = FakeReminderPort();
      final fireAt = DateTime.now().add(const Duration(days: 1));
      await port.schedule(
        id: 1,
        title: 't',
        body: 'b',
        fireAt: fireAt,
        exact: false,
      );
      expect(port.scheduled.single.fireAt, fireAt);
    });
  });

  group('overdue reconcile through a slow scheduling path', () {
    test('stale now still schedules a strictly-future fire, once',
        () async {
      final port = SlowPort(PluginReminderNotifications());
      final scheduler = ReminderScheduler(db: db, port: port);
      final reconcileStart = DateTime.now();

      final first = await scheduler.reconcile('uid-1', [
        overdueService(now: reconcileStart),
      ]);

      expect(first.scheduled, 1);
      expect(first.failed, isEmpty);
      expect(os.zoned, hasLength(1));
      // Clamped, not frozen: strictly after the reconcile start despite
      // the 150 ms stall that doomed the unclamped call on-device.
      expect(os.zoned.single.fireAt.isAfter(reconcileStart), isTrue);
      expect(
        (await db.select(db.reminderDeliveries).get()).map((r) => r.id),
        contains('svc:uid-1:bike-1:1'),
      );

      // Fire-once survives the fix: identical rerun schedules nothing.
      final second = await scheduler.reconcile('uid-1', [
        overdueService(now: DateTime.now()),
      ]);
      expect(second.scheduled, 0);
      expect(os.zoned, hasLength(1));
    });
  });

  group('boot restore of persisted overdue reminders', () {
    Future<void> seedSnapshot({
      required String id,
      required DateTime fireAt,
    }) {
      return db
          .into(db.reminderScheduled)
          .insert(
            ReminderScheduledCompanion.insert(
              id: id,
              ownerUid: 'uid-1',
              category: 'service',
              fireAtMillis: fireAt.millisecondsSinceEpoch,
              title: 'Service overdue',
              body: 'overdue',
            ),
          );
    }

    ReminderScheduler scheduler() => ReminderScheduler(
      db: db,
      port: PluginReminderNotifications(),
    );

    test('past undelivered row restores as a strictly-future fire',
        () async {
      final before = DateTime.now();
      await seedSnapshot(
        id: 'svc:uid-1:bike-1:1',
        fireAt: before.subtract(const Duration(days: 2)),
      );

      await scheduler().restoreFromSnapshot();

      expect(os.zoned, hasLength(1));
      expect(os.zoned.single.fireAt.isAfter(before), isTrue);
    });

    test('past delivered row stays silent (once-only)', () async {
      await seedSnapshot(
        id: 'svc:uid-1:bike-1:1',
        fireAt: DateTime.now().subtract(const Duration(days: 2)),
      );
      await db
          .into(db.reminderDeliveries)
          .insert(
            ReminderDeliveriesCompanion.insert(
              id: 'svc:uid-1:bike-1:1',
              firedAtMillis: DateTime.now().millisecondsSinceEpoch,
            ),
          );

      await scheduler().restoreFromSnapshot();

      expect(os.zoned, isEmpty);
    });

    test('future rows keep their exact stored fire time', () async {
      final fireAt = DateTime.now().add(const Duration(days: 5));
      await seedSnapshot(id: 'svc:uid-1:bike-1:1', fireAt: fireAt);

      await scheduler().restoreFromSnapshot();

      expect(os.zoned, hasLength(1));
      // Untouched by the clamp: the stored instant, to the millisecond.
      expect(
        os.zoned.single.fireAt.millisecondsSinceEpoch,
        fireAt.millisecondsSinceEpoch,
      );
    });
  });
}
