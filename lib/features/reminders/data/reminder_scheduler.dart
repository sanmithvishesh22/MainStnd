// T-315 — reminder reconciliation engine.
//
// The heart of the ticket: computes
//   desired scheduled reminders vs currently scheduled reminders
//     → cancel stale, schedule missing, replace moved, leave unchanged.
//
// Design notes (all locked or ticket-mandated):
// - Idempotent: same inputs twice → same scheduled state, no duplicates.
//   Plugin schedule() with an existing id REPLACES, and the snapshot
//   table records exactly what was last reconciled.
// - Past-due desired items fire immediately ONCE: the id lands in the
//   deliveries table, and later reconciles skip delivered ids while
//   they stay past-due. Without this, every reconcile would re-fire.
// - Single-flight per uid (same keyed-Future pattern as the push
//   processor's D5 single-flight).
// - Never crashes the caller: per-operation failures are logged
//   (debugPrint — the hydrator precedent) and retried next run; the
//   result reports what failed.
// - Sign-out path uses [cancelForUser] BEFORE any local wipe: plugin
//   schedules are cancelled while the snapshot still names them, then
//   snapshot/deliveries/settings rows for the uid are deleted.

// ignore_for_file: prefer_initializing_formals
// (Named public params onto private fields; same reason as
// vehicle_resolution_service.dart.)

import 'package:flutter/foundation.dart';

import '../../../core/database/app_database.dart';
import '../domain/desired_reminder.dart';
import 'notification_port.dart';

/// Outcome of one reconcile pass. Failures are retryable next run.
class ReconcileResult {
  const ReconcileResult({
    required this.scheduled,
    required this.cancelled,
    required this.failed,
  });

  final int scheduled;
  final int cancelled;
  final List<String> failed;
}

class ReminderScheduler {
  ReminderScheduler({required AppDatabase db, required ReminderNotificationPort port})
    : _db = db,
      _port = port;

  final AppDatabase _db;
  final ReminderNotificationPort _port;

  final Map<String, Future<ReconcileResult>> _inFlight = {};

  /// Reconciles [desired] for [ownerUid]: diffs against the last
  /// reconciled snapshot (ground truth for fire times — the plugin
  /// does not report them), applies cancels/schedules, persists the
  /// new snapshot, and records immediate fires in the deliveries log.
  Future<ReconcileResult> reconcile(
    String ownerUid,
    List<DesiredReminder> desired,
  ) {
    return _inFlight[ownerUid] ??= _run(ownerUid, desired).whenComplete(() {
      _inFlight.remove(ownerUid);
    });
  }

  Future<ReconcileResult> _run(
    String ownerUid,
    List<DesiredReminder> desired,
  ) async {
    final now = DateTime.now();
    final failedCancel = <String>{};
    final failedSchedule = <String>{};
    var scheduled = 0;
    var cancelled = 0;

    final delivered = (await (_db.select(
      _db.reminderDeliveries,
    )).get()).map((r) => r.id).toSet();

    final previous =
        await (_db.select(
          _db.reminderScheduled,
        )..where((t) => t.ownerUid.equals(ownerUid))).get();
    final previousById = {for (final r in previous) r.id: r};

    final desiredById = <String, DesiredReminder>{};
    for (final item in desired) {
      if (item.ownerUid != ownerUid) continue;
      desiredById[item.id] = item;
    }

    // Cancel stale: previously scheduled but no longer desired.
    for (final old in previous) {
      if (desiredById.containsKey(old.id)) continue;
      try {
        await _port.cancel(reminderIntId(old.id));
        cancelled++;
      } catch (e) {
        debugPrint('T-315 reconcile: cancel failed for ${old.id}: $e');
        failedCancel.add(old.id);
      }
    }

    // Past-due desired items fire immediately once, then join the
    // delivered log so later runs stay silent while still overdue.
    // Future items schedule normally; moved ones (same id, new time
    // or copy) replace via the plugin's same-id semantics.
    var snapshotChanged = cancelled > 0;
    for (final item in desiredById.values) {
      final old = previousById[item.id];
      final unchanged =
          old != null &&
          old.fireAtMillis == item.fireAt.millisecondsSinceEpoch &&
          old.title == item.title &&
          old.body == item.body;
      if (unchanged) continue;
      snapshotChanged = true;
      try {
        if (!item.fireAt.isAfter(now)) {
          if (delivered.contains(item.id)) continue;
          await _port.schedule(
            id: reminderIntId(item.id),
            title: item.title,
            body: item.body,
            fireAt: now,
            exact: false,
          );
          await _db
              .into(_db.reminderDeliveries)
              .insertOnConflictUpdate(
                ReminderDeliveriesCompanion.insert(
                  id: item.id,
                  firedAtMillis: now.millisecondsSinceEpoch,
                ),
              );
          scheduled++;
        } else {
          final permission = await _port.permissionState();
          if (!permission.canSchedule) {
            failedSchedule.add(item.id);
            continue;
          }
          await _port.schedule(
            id: reminderIntId(item.id),
            title: item.title,
            body: item.body,
            fireAt: item.fireAt,
            exact: permission.exactAlarmsGranted,
          );
          scheduled++;
        }
      } catch (e) {
        debugPrint('T-315 reconcile: schedule failed for ${item.id}: $e');
        failedSchedule.add(item.id);
      }
    }

    // Snapshot := desired minus failed schedules, plus failed cancels
    // retained from the previous snapshot (for this owner only). Failed
    // entries are deliberately EXCLUDED/re-retained so the next run
    // retries them instead of mistaking them for converged state:
    // a failed schedule is absent from the snapshot (looks new next
    // run), a failed cancel is present but absent from desired (cancel
    // retried next run). Crash between plugin apply and this write
    // self-heals: same-id schedule() replaces, and cancel() of an
    // absent id is a no-op, so the next run converges.
    final failed = [...failedCancel, ...failedSchedule];
    if (snapshotChanged || failed.isNotEmpty) {
      await (_db.delete(
        _db.reminderScheduled,
      )..where((t) => t.ownerUid.equals(ownerUid))).go();
      for (final item in desiredById.values) {
        if (failedSchedule.contains(item.id)) continue;
        await _db
            .into(_db.reminderScheduled)
            .insertOnConflictUpdate(
              ReminderScheduledCompanion.insert(
                id: item.id,
                ownerUid: item.ownerUid,
                category: item.category.name,
                fireAtMillis: item.fireAt.millisecondsSinceEpoch,
                title: item.title,
                body: item.body,
              ),
            );
      }
      for (final old in previous) {
        if (failedCancel.contains(old.id)) {
          await _db
              .into(_db.reminderScheduled)
              .insertOnConflictUpdate(
                ReminderScheduledCompanion.insert(
                  id: old.id,
                  ownerUid: old.ownerUid,
                  category: old.category,
                  fireAtMillis: old.fireAtMillis,
                  title: old.title,
                  body: old.body,
                ),
              );
        }
      }
    }

    return ReconcileResult(
      scheduled: scheduled,
      cancelled: cancelled,
      failed: failed,
    );
  }

  /// Re-registers schedules from the persisted snapshot (boot path).
  /// No recomputation, no providers, no network: the snapshot holds
  /// exact payloads. Stale rows (owner wiped) simply do not exist.
  /// Past-due rows already recorded in the deliveries log are skipped —
  /// they fired before the reboot and must not fire twice.
  Future<void> restoreFromSnapshot() async {
    final rows = await _db.select(_db.reminderScheduled).get();
    final delivered = (await (_db.select(
      _db.reminderDeliveries,
    )).get()).map((r) => r.id).toSet();
    final now = DateTime.now();
    for (final row in rows) {
      if (DateTime.fromMillisecondsSinceEpoch(row.fireAtMillis).isBefore(now) &&
          delivered.contains(row.id)) {
        continue;
      }
      try {
        final permission = await _port.permissionState();
        if (!permission.canSchedule) return;
        await _port.schedule(
          id: reminderIntId(row.id),
          title: row.title,
          body: row.body,
          fireAt: DateTime.fromMillisecondsSinceEpoch(row.fireAtMillis),
          exact: permission.exactAlarmsGranted,
        );
      } catch (e) {
        debugPrint('T-315 boot restore: schedule failed for ${row.id}: $e');
      }
    }
  }

  /// Cancels every scheduled notification for [ownerUid] and deletes
  /// that owner's derived reminder state (snapshot, deliveries).
  /// Call BEFORE any local wipe or sign-out: cancellation needs the
  /// snapshot rows the wipe would delete. Scoped to [ownerUid]: other
  /// owners' snapshot rows and delivery memory are untouched (delivery
  /// ids are owner-namespaced, see [reminderBelongsTo]).
  ///
  /// Rider SETTINGS are deliberately NOT touched here: this runs before
  /// SignOutGuard decides, and a refused sign-out must leave settings
  /// exactly as they were. Settings cleanup on the success path belongs
  /// to `AppDatabase.clearRiderData`, which already wipes the settings
  /// table inside the guarded sequence.
  Future<void> cancelForUser(String ownerUid) async {
    final rows =
        await (_db.select(
          _db.reminderScheduled,
        )..where((t) => t.ownerUid.equals(ownerUid))).get();
    for (final row in rows) {
      try {
        await _port.cancel(reminderIntId(row.id));
      } catch (e) {
        debugPrint('T-315 sign-out cancel failed for ${row.id}: $e');
      }
    }
    await (_db.delete(
      _db.reminderScheduled,
    )..where((t) => t.ownerUid.equals(ownerUid))).go();
    final deliveries = await _db.select(_db.reminderDeliveries).get();
    for (final row in deliveries) {
      if (!reminderBelongsTo(row.id, ownerUid)) continue;
      await (_db.delete(
        _db.reminderDeliveries,
      )..where((t) => t.id.equals(row.id))).go();
    }
    // No settings deletion here: clearRiderData owns it on the success
    // path (see doc comment above).
  }
}
