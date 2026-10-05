// Legacy fill-up timestamp repair: the offset-less backend serialization era.
//
// ROOT CAUSE (5 Oct 2026, 900 km fill-up displayed as 6/10/2026):
// `BackendSyncWriter._jsonSafe` used to emit `DateTime.toIso8601String()`,
// which carries NO zone offset for local times (e.g. a 5 Oct 20:35:12 IST
// fill-up went out as "2026-10-05T20:35:12.000"). The sync worker parses
// ISO with JS `Date.parse`, which reads an offset-less string as UTC, so
// Firestore stored 20:35 UTC instead of 15:05 UTC (+5:30). The corrupted
// instant then round-tripped back through pull and overwrote the correct
// local row (pull-back answer), so history rendered 6 Oct 02:05 IST.
//
// The transport now emits UTC (`Z`-suffixed), which fixes all NEW writes.
// Rows already corrupted by the old path need a one-time, evidence-gated
// repair: reinterpret the stored UTC wall clock as the device-local wall
// clock it originally was.
//
// CORRUPTION SIGNATURE (deliberately narrow — see below for why each
// clause exists):
//   event - reference == deviceZoneOffsetAt(reference)  (±60 s)
// where `reference` is the row's own `updated_at` (local commit time,
// always present). A manual fill-up has event ≈ reference (diff ~0), and
// an OCR receipt date is a midnight hours away — neither lands within a
// minute of exactly-one-offset-ahead. Additional guards:
// - offset == 0 (UTC-zone devices) → never repair: the old bug was a
//   no-op there, and every same-second manual entry would trivially match.
// - event exactly midnight UTC → never repair: date-only values carry no
//   time-of-day evidence, and a local midnight round-trips to the same
//   calendar day in every positive-offset zone, so they were never shifted.
// - legacy rows with no usable reference are preserved, never guessed.
//
// This repairs data, not display: history rendering (`toLocal()` calendar
// components) was always correct for true instants and is unchanged, so
// valid rows (including the July/4-Oct seeds) keep their displayed dates.

import 'package:drift/drift.dart' show Value;

import '../../../core/database/app_database.dart';

/// Tolerance around the exact offset match: covers construct→commit skew
/// (same UI tap, milliseconds), the backend REQUEST_TIME lag of a few
/// seconds behind the commit, and Drift's one-second truncation. Anything
/// wider would start admitting real future receipt dates.
const Duration kLegacyRepairTolerance = Duration(seconds: 60);

/// The device zone offset in effect at [instant]: local wall components
/// re-expressed as UTC, minus the instant itself. Computed per instant so
/// DST transitions use the offset then in force, not today's.
Duration deviceZoneOffsetAt(DateTime instant) {
  final local = instant.toLocal();
  final wallAsUtc = DateTime.utc(
    local.year,
    local.month,
    local.day,
    local.hour,
    local.minute,
    local.second,
    local.millisecond,
    local.microsecond,
  );
  return Duration(
    milliseconds:
        wallAsUtc.millisecondsSinceEpoch - instant.millisecondsSinceEpoch,
  );
}

/// True only when [event] carries the deterministic fingerprint of the old
/// offset-less serialization: it sits exactly one device offset ahead of
/// [reference] (the row's own commit time), i.e. local wall components
/// were stored as UTC. [offset] must be the device offset at [reference]
/// (see [deviceZoneOffsetAt]); tests inject explicit offsets so they are
/// independent of the runner's timezone.
bool isLegacyOffsetShiftedEvent({
  required DateTime event,
  required DateTime reference,
  required Duration offset,
  Duration tolerance = kLegacyRepairTolerance,
}) {
  // The old path was lossless in UTC: nothing to repair, and every
  // same-second manual entry would otherwise match trivially.
  if (offset == Duration.zero) return false;
  // Date-only values have no time-of-day evidence and never shifted a
  // calendar day under this bug; leave them alone.
  final utc = event.toUtc();
  if (utc.hour == 0 &&
      utc.minute == 0 &&
      utc.second == 0 &&
      utc.millisecond == 0 &&
      utc.microsecond == 0) {
    return false;
  }
  final skew =
      (event.millisecondsSinceEpoch - reference.millisecondsSinceEpoch) -
          offset.inMilliseconds;
  return skew.abs() <= tolerance.inMilliseconds;
}

/// Reinterprets [event]'s UTC wall clock as device-local wall clock: the
/// exact inverse of storing local walls as UTC. The result keeps [event]'s
/// sub-second component; only the zone mis-tag is undone.
DateTime repairLegacyShiftedEvent({
  required DateTime event,
  required Duration offset,
}) {
  return DateTime.fromMillisecondsSinceEpoch(
    event.millisecondsSinceEpoch - offset.inMilliseconds,
    isUtc: true,
  );
}

/// Repairs persisted source rows corrupted by the old offset-less backend
/// serialization, once and idempotently: re-running finds no matches.
///
/// For every `fill_ups` row whose timestamp matches
/// [isLegacyOffsetShiftedEvent] against its own `updated_at`, rewrites the
/// timestamp to the repaired instant. Repaired rows attributable to a bike
/// with a known owner are re-queued for sync (operation `create`, whose
/// `set()` semantics upsert idempotently) so Firestore converges to the
/// true instant; rows already referenced by ANY queue entry — pending retry
/// or terminally failed — are never duplicated or resurrected, and
/// unattributed (pre-v7 NULL bikeId) or ownerless rows are fixed locally
/// only. Returns the number of rows repaired.
///
/// [zoneOffsetOverride] is a test seam so tests can deterministically use
/// e.g. IST regardless of the runner's timezone; production passes nothing
/// and uses the device zone at each row's own commit time.
Future<int> repairLegacyFillUpTimestamps(
  AppDatabase db, {
  Duration Function(DateTime)? zoneOffsetOverride,
}) async {
  final rows = await db.select(db.fillUps).get();
  if (rows.isEmpty) return 0;

  final metrics = await db.select(db.riderMetrics).get();
  final ownerUid = metrics.isEmpty ? null : metrics.first.ownerUid;

  var fixed = 0;
  final now = DateTime.now();
  final offsetFor = zoneOffsetOverride ?? deviceZoneOffsetAt;

  await db.transaction(() async {
    for (final row in rows) {
      final offset = offsetFor(row.updatedAt);
      if (!isLegacyOffsetShiftedEvent(
        event: row.timestamp,
        reference: row.updatedAt,
        offset: offset,
      )) {
        continue;
      }
      final repaired = repairLegacyShiftedEvent(
        event: row.timestamp,
        offset: offset,
      );
      await (db.update(db.fillUps)..where((t) => t.id.equals(row.id))).write(
        FillUpsCompanion(timestamp: Value(repaired)),
      );
      fixed++;

      // Re-queue so the backend converges; never duplicate or resurrect.
      if (row.bikeId == null || ownerUid == null) continue;
      final queued = await (db.select(db.syncQueueEntries)
            ..where((t) => t.entityId.equals(row.id)))
          .get();
      if (queued.isNotEmpty) continue;
      await db.into(db.syncQueueEntries).insert(
            SyncQueueEntriesCompanion.insert(
              ownerUid: ownerUid,
              entityType: 'fill_up',
              entityId: row.id,
              parentPath: 'users/$ownerUid/bikes/${row.bikeId}',
              operation: 'create',
              syncStatus: 'pending',
              createdAt: now,
            ),
          );
    }
  });

  return fixed;
}
