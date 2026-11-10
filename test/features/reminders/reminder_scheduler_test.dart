// T-315 — reconciliation engine tests.
//
// Two seams, kept distinct on purpose. The fake port (strict-future
// invariant, like the production plugin) drives scheduler unit tests:
// idempotency, stale cancellation, move-replace, user isolation, and
// retryable (never crashing, never fake-success) error behavior. The
// real adapter over the mocked OS edge drives behavior tests where an
// immediate fire must actually succeed (past-due, coverage, sign-out
// delivery memory): the strict fake would reject the scheduler's
// frozen `now` exactly like the device did, while production clamps
// it — see reminder_overdue_regression_test.dart. The real Drift
// snapshot and delivery tables provide ground truth in both layers.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/reminders/data/notification_port.dart';
import 'package:mainstnd/features/reminders/data/plugin_adapter.dart';
import 'package:mainstnd/features/reminders/data/reminder_scheduler.dart';
import 'package:mainstnd/features/reminders/data/reminder_settings_repository.dart';
import 'package:mainstnd/features/reminders/domain/desired_reminder.dart';

import 'fake_reminder_port.dart';
import 'mock_notification_channel.dart';

DesiredReminder serviceItem({
  String uid = 'uid-1',
  String bikeId = 'bike-1',
  int serviceNumber = 1,
  int daysRemaining = 60,
  bool isOverdue = false,
  bool isEstimated = false,
  int leadDays = 7,
  DateTime? now,
}) => buildServiceDesired(
  uid: uid,
  bikeId: bikeId,
  bikeLabel: 'Test Bike',
  serviceNumber: serviceNumber,
  serviceLabel: '1st Service',
  kmRemaining: null,
  daysRemaining: daysRemaining,
  isOverdue: isOverdue,
  isEstimated: isEstimated,
  leadDays: leadDays,
  now: now ?? DateTime.now(),
)!;

DesiredReminder docItem({
  String uid = 'uid-1',
  String bikeId = 'bike-1',
  String documentId = 'doc-1',
  bool isInsurance = true,
  int leadDays = 30,
  DateTime? expiryDate,
  DateTime? now,
}) => buildDocumentDesired(
  uid: uid,
  bikeId: bikeId,
  documentId: documentId,
  isInsurance: isInsurance,
  typeLabel: isInsurance ? 'Insurance' : 'Pollution Certificate (PUC)',
  expiryDate: expiryDate ?? DateTime.now().add(const Duration(days: 90)),
  leadDays: leadDays,
  now: now ?? DateTime.now(),
);

DesiredReminder coverageItem({String uid = 'uid-1', int captureId = 9}) =>
    ReminderCopy.coverage(
      uid: uid,
      captureId: captureId,
      brand: 'Honda',
      model: 'Activa',
      fireAt: DateTime.now(),
    );

void main() {
  late AppDatabase db;
  late FakeReminderPort port;
  late ReminderScheduler scheduler;
  late MockNotificationOs os;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    port = FakeReminderPort();
    scheduler = ReminderScheduler(db: db, port: port);
    os = MockNotificationOs();
    os.install();
  });

  tearDown(() async {
    os.uninstall();
    await db.close();
  });

  /// Scheduler over the production adapter + mocked OS edge, for tests
  /// where an immediate fire must succeed end to end (the strict fake
  /// rejects frozen `now` by design — see the file header).
  ReminderScheduler liveScheduler() =>
      ReminderScheduler(db: db, port: PluginReminderNotifications());

  Future<List<ScheduledReminderRow>> snapshot(String uid) =>
      (db.select(
        db.reminderScheduled,
      )..where((t) => t.ownerUid.equals(uid))).get();

  test('a future service reminder schedules and snapshots', () async {
    final result = await scheduler.reconcile('uid-1', [serviceItem()]);

    expect(result.scheduled, 1);
    expect(result.cancelled, 0);
    expect(result.failed, isEmpty);
    expect(port.scheduled, hasLength(1));
    expect(
      port.scheduled.single.id,
      reminderIntId('svc:uid-1:bike-1:1'),
    );
    expect(await snapshot('uid-1'), hasLength(1));
  });

  test('two identical reconciliations schedule nothing twice', () async {
    final desired = [serviceItem(), docItem()];
    final first = await scheduler.reconcile('uid-1', desired);
    final second = await scheduler.reconcile('uid-1', desired);

    expect(first.scheduled, 2);
    expect(second.scheduled, 0);
    expect(second.cancelled, 0);
    expect(second.failed, isEmpty);
    expect(port.scheduled, hasLength(2));
  });

  test('concurrent reconciliations single-flight into one run', () async {
    final results = await Future.wait([
      scheduler.reconcile('uid-1', [serviceItem()]),
      scheduler.reconcile('uid-1', [serviceItem()]),
    ]);

    // One plugin run, shared by both callers.
    expect(port.scheduled, hasLength(1));
    expect(results[0].scheduled, 1);
    expect(results[1].scheduled, 1);
  });

  test('a disappeared reminder is cancelled, survivors untouched', () async {
    await scheduler.reconcile('uid-1', [serviceItem(), docItem()]);
    final callsAfterFirst = port.scheduled.length;

    final result = await scheduler.reconcile('uid-1', [serviceItem()]);

    expect(result.cancelled, 1);
    expect(
      port.cancelled,
      contains(reminderIntId('doc:uid-1:bike-1:doc-1')),
    );
    expect(
      port.cancelled,
      isNot(contains(reminderIntId('svc:uid-1:bike-1:1'))),
    );
    // The survivor is unchanged: not re-scheduled.
    expect(port.scheduled, hasLength(callsAfterFirst));
    expect(
      (await snapshot('uid-1')).map((r) => r.id),
      ['svc:uid-1:bike-1:1'],
    );
  });

  test('service logged (empty desired) cancels the old notification', () async {
    await scheduler.reconcile('uid-1', [serviceItem()]);
    final result = await scheduler.reconcile('uid-1', []);

    expect(result.cancelled, 1);
    expect(
      port.cancelled,
      contains(reminderIntId('svc:uid-1:bike-1:1')),
    );
    expect(await snapshot('uid-1'), isEmpty);
  });

  test('a moved trigger replaces via same-id schedule, snapshot follows',
      () async {
    await scheduler.reconcile('uid-1', [serviceItem(daysRemaining: 60)]);

    final result = await scheduler.reconcile('uid-1', [
      serviceItem(daysRemaining: 90),
    ]);

    expect(result.scheduled, 1);
    // Same id: replaced, never cancelled as stale.
    expect(result.cancelled, 0);
    expect(port.cancelled, isEmpty);
    final calls = port.scheduled
        .where((c) => c.id == reminderIntId('svc:uid-1:bike-1:1'))
        .toList();
    expect(calls, hasLength(2));
    expect(calls.last.fireAt.isAfter(calls.first.fireAt), isTrue);
    final row = (await snapshot('uid-1')).single;
    expect(
      row.fireAtMillis,
      serviceItem(daysRemaining: 90).fireAt.millisecondsSinceEpoch,
    );
  });

  test('estimated reminders schedule like history-backed ones', () async {
    final result = await scheduler.reconcile('uid-1', [
      serviceItem(isEstimated: true),
    ]);
    expect(result.scheduled, 1);
    expect(port.scheduled.single.body, startsWith('Estimated '));
  });

  test('past-due service fires immediately once, never repeatedly', () async {
    // End-to-end through the production clamp: the frozen `now` the
    // scheduler passes would be rejected by a strict port (as on-device
    // before the fix); the adapter lands it strictly in the future.
    final live = liveScheduler();
    final overdue = serviceItem(daysRemaining: -30, isOverdue: true);
    final first = await live.reconcile('uid-1', [overdue]);
    final second = await live.reconcile('uid-1', [overdue]);

    expect(first.scheduled, 1);
    expect(second.scheduled, 0);
    expect(os.zoned, hasLength(1));
    // The immediate fire goes out at reconciling time, not the past date.
    expect(
      os.zoned.single.fireAt.isAfter(overdue.fireAt),
      isTrue,
    );
  });

  test('a past-due reminder with changed copy still fires only once',
      () async {
    final live = liveScheduler();
    await live.reconcile('uid-1', [
      serviceItem(daysRemaining: -30, isOverdue: true),
    ]);
    final result = await live.reconcile('uid-1', [
      serviceItem(daysRemaining: -31, isOverdue: true),
    ]);

    expect(result.scheduled, 0);
    expect(os.zoned, hasLength(1));
  });

  test('documents are independent: one edit reschedules one', () async {
    final now = DateTime.now();
    await scheduler.reconcile('uid-1', [
      docItem(documentId: 'ins-1', isInsurance: true),
      docItem(documentId: 'puc-1', isInsurance: false),
    ]);

    final result = await scheduler.reconcile('uid-1', [
      docItem(documentId: 'ins-1', isInsurance: true),
      docItem(
        documentId: 'puc-1',
        isInsurance: false,
        expiryDate: now.add(const Duration(days: 200)),
      ),
    ]);

    expect(result.scheduled, 1);
    expect(result.cancelled, 0);
    expect(port.cancelled, isEmpty);
    expect(
      port.scheduled
          .where((c) => c.id == reminderIntId('doc:uid-1:bike-1:puc-1')),
      hasLength(2),
    );
  });

  test('a removed document cancels its notification', () async {
    await scheduler.reconcile('uid-1', [docItem()]);
    final result = await scheduler.reconcile('uid-1', []);

    expect(result.cancelled, 1);
    expect(
      port.cancelled,
      contains(reminderIntId('doc:uid-1:bike-1:doc-1')),
    );
  });

  test('coverage resolution fires immediately once', () async {
    final live = liveScheduler();
    final first = await live.reconcile('uid-1', [coverageItem()]);
    final second = await live.reconcile('uid-1', [coverageItem()]);

    expect(first.scheduled, 1);
    expect(second.scheduled, 0);
    expect(os.zoned, hasLength(1));
    expect(
      os.zoned.single.id,
      reminderIntId('cov:uid-1:9'),
    );
  });

  test('unresolved coverage (nothing desired) stays silent', () async {
    final result = await scheduler.reconcile('uid-1', []);
    expect(result.scheduled, 0);
    expect(result.cancelled, 0);
    expect(port.scheduled, isEmpty);
  });

  test('different uids cannot touch each other', () async {
    await scheduler.reconcile('uid-1', [serviceItem()]);
    final otherIntId = reminderIntId('svc:uid-1:bike-1:1');

    // uid-2 reconciles empty: uid-1's plugin schedule and snapshot survive.
    final result = await scheduler.reconcile('uid-2', []);
    expect(result.cancelled, 0);
    expect(port.cancelled, isNot(contains(otherIntId)));
    expect(await snapshot('uid-1'), hasLength(1));
    expect(await snapshot('uid-2'), isEmpty);

    // Items owned by another uid are filtered out of a run.
    final filtered = await scheduler.reconcile('uid-2', [serviceItem()]);
    expect(filtered.scheduled, 0);
    expect(port.scheduled, hasLength(1));
  });

  test('sign-out cancels schedules before state is removed', () async {
    final live = liveScheduler();
    await live.reconcile('uid-1', [serviceItem(), docItem()]);
    await live.reconcile('uid-2', [coverageItem(uid: 'uid-2')]);

    await live.cancelForUser('uid-1');

    expect(
      os.cancelled,
      containsAll([
        reminderIntId('svc:uid-1:bike-1:1'),
        reminderIntId('doc:uid-1:bike-1:doc-1'),
      ]),
    );
    expect(
      os.cancelled,
      isNot(contains(reminderIntId('cov:uid-2:9'))),
    );
    expect(await snapshot('uid-1'), isEmpty);
    // The other owner's schedule and fire-once memory survive.
    expect(await snapshot('uid-2'), hasLength(1));
    final deliveries = await db.select(db.reminderDeliveries).get();
    expect(
      deliveries.map((r) => r.id),
      contains('cov:uid-2:9'),
    );
  });

  test('sign-out clears the owner delivery memory but keeps others',
      () async {
    final live = liveScheduler();
    await live.reconcile('uid-1', [coverageItem()]);
    await live.reconcile('uid-2', [coverageItem(uid: 'uid-2')]);

    await live.cancelForUser('uid-1');

    final remaining =
        (await db.select(db.reminderDeliveries).get())
            .map((r) => r.id)
            .toSet();
    expect(remaining, isNot(contains('cov:uid-1:9')));
    expect(remaining, contains('cov:uid-2:9'));
  });

  // T-315 sign-out defect: cancelForUser runs BEFORE SignOutGuard
  // decides, in both the dashboard and verify-email flows (same shared
  // seam), so a refused sign-out must leave settings exactly as they
  // were. Schedules/deliveries are derived state and still clear.
  test('refused sign-out preserves reminder settings exactly', () async {
    final settingsRepo = ReminderSettingsRepository(db);
    const configured = ReminderSettingsValue(
      serviceEnabled: true,
      serviceLeadDays: 3,
      insuranceEnabled: false,
      insuranceLeadDays: 30,
      pucEnabled: true,
      pucLeadDays: 3,
      coverageEnabled: false,
      coverageLeadDays: 0,
    );
    await settingsRepo.save('uid-1', configured);
    await settingsRepo.save('uid-2', configured);
    final live = liveScheduler();
    await live.reconcile('uid-1', [serviceItem(), docItem()]);

    // The pre-guard step both sign-out flows share.
    await live.cancelForUser('uid-1');

    // Derived state cleared, plugin schedules cancelled...
    expect(await snapshot('uid-1'), isEmpty);
    expect(
      os.cancelled,
      containsAll([
        reminderIntId('svc:uid-1:bike-1:1'),
        reminderIntId('doc:uid-1:bike-1:doc-1'),
      ]),
    );
    // ...but rider settings survive byte-for-byte, for both owners.
    for (final uid in ['uid-1', 'uid-2']) {
      final loaded = await settingsRepo.load(uid);
      expect(loaded.serviceEnabled, isTrue);
      expect(loaded.serviceLeadDays, 3);
      expect(loaded.insuranceEnabled, isFalse);
      expect(loaded.insuranceLeadDays, 30);
      expect(loaded.pucEnabled, isTrue);
      expect(loaded.pucLeadDays, 3);
      expect(loaded.coverageEnabled, isFalse);
      expect(loaded.coverageLeadDays, 0);
    }
  });

  // Companion: on the SUCCESS path the guarded wipe still owns settings
  // cleanup, so nothing lingers after a real sign-out.
  test('successful sign-out wipe clears settings via clearRiderData',
      () async {
    final settingsRepo = ReminderSettingsRepository(db);
    await settingsRepo.save(
      'uid-1',
      const ReminderSettingsValue(
        serviceEnabled: true,
        serviceLeadDays: 3,
        insuranceEnabled: true,
        insuranceLeadDays: 30,
        pucEnabled: true,
        pucLeadDays: 3,
        coverageEnabled: true,
        coverageLeadDays: 0,
      ),
    );
    await db.clearRiderData(ownerUid: 'uid-1');
    expect(
      await db.select(db.reminderSettings).get(),
      isEmpty,
    );
    expect(
      (await settingsRepo.load('uid-1')).serviceLeadDays,
      ReminderSettingsValue.defaults().serviceLeadDays,
    );
  });

  test('schedule failures are reported, not crashes, and retried', () async {
    final intId = reminderIntId('svc:uid-1:bike-1:1');
    port.failScheduleIds.add(intId);

    final failed = await scheduler.reconcile('uid-1', [serviceItem()]);
    expect(failed.scheduled, 0);
    expect(failed.failed, contains('svc:uid-1:bike-1:1'));
    expect(port.scheduled, isEmpty);

    // The failed item was kept out of the snapshot, so the next run
    // picks it up again instead of mistaking it for converged state.
    port.failScheduleIds.clear();
    final retried = await scheduler.reconcile('uid-1', [serviceItem()]);
    expect(retried.scheduled, 1);
    expect(retried.failed, isEmpty);
  });

  test('cancel failures are retained and retried next run', () async {
    await scheduler.reconcile('uid-1', [serviceItem()]);
    port.failCancelIds.add(reminderIntId('svc:uid-1:bike-1:1'));

    final failed = await scheduler.reconcile('uid-1', []);
    expect(failed.cancelled, 0);
    expect(failed.failed, contains('svc:uid-1:bike-1:1'));
    // Retained in the snapshot so the cancel is attempted again.
    expect(await snapshot('uid-1'), hasLength(1));

    port.failCancelIds.clear();
    final retried = await scheduler.reconcile('uid-1', []);
    expect(retried.cancelled, 1);
    expect(await snapshot('uid-1'), isEmpty);
  });

  test('permission denial never crashes and recovers on grant', () async {
    port.permission = const ReminderPermission(
      notificationsGranted: false,
      exactAlarmsGranted: false,
    );

    final denied = await scheduler.reconcile('uid-1', [serviceItem()]);
    expect(denied.scheduled, 0);
    expect(denied.failed, contains('svc:uid-1:bike-1:1'));
    expect(port.scheduled, isEmpty);

    port.permission = const ReminderPermission(
      notificationsGranted: true,
      exactAlarmsGranted: true,
    );
    final granted = await scheduler.reconcile('uid-1', [serviceItem()]);
    expect(granted.scheduled, 1);
    expect(granted.failed, isEmpty);
  });

  test('boot path re-registers the persisted snapshot', () async {
    await scheduler.reconcile('uid-1', [serviceItem(), docItem()]);
    port.scheduled.clear();

    await scheduler.restoreFromSnapshot();

    expect(
      port.scheduled.map((c) => c.id).toSet(),
      {
        reminderIntId('svc:uid-1:bike-1:1'),
        reminderIntId('doc:uid-1:bike-1:doc-1'),
      },
    );
  });
}
