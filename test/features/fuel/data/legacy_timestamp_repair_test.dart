// Legacy offset-shifted timestamp repair (5 Oct -> 6 Oct regression).
//
// Pure-signature tests use explicit offsets so they are independent of the
// runner's timezone; the DB repair test injects IST the same way.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/fuel/data/legacy_timestamp_repair.dart';

const _ist = Duration(hours: 5, minutes: 30);
const _est = Duration(hours: -5);

void main() {
  group('isLegacyOffsetShiftedEvent', () {
    test('detects the exact 900 km record shape (wall-as-UTC, +5:30)', () {
      // Correct device event: 5 Oct 15:05:12 UTC (= 20:35:12 IST).
      final reference = DateTime.utc(2026, 10, 5, 15, 5, 12);
      // Corrupted: same wall clock re-tagged as UTC.
      final event = DateTime.utc(2026, 10, 5, 20, 35, 12);
      expect(
        isLegacyOffsetShiftedEvent(
          event: event,
          reference: reference,
          offset: _ist,
        ),
        isTrue,
      );
      // Repair recovers the true instant (same second as the commit).
      expect(
        repairLegacyShiftedEvent(event: event, offset: _ist),
        reference,
      );
    });

    test('valid normal timestamp (event == commit) is unchanged', () {
      final at = DateTime.utc(2026, 10, 5, 15, 5, 12);
      expect(
        isLegacyOffsetShiftedEvent(
          event: at,
          reference: at,
          offset: _ist,
        ),
        isFalse,
      );
    });

    test('new UTC-Z timestamp (post-fix state) is unchanged', () {
      // Post-fix rows store the true instant; re-scanning must be a no-op.
      final at = DateTime.utc(2026, 10, 5, 15, 5, 12);
      expect(
        isLegacyOffsetShiftedEvent(
          event: at,
          reference: at,
          offset: _ist,
        ),
        isFalse,
      );
    });

    test('exactly-midnight-UTC events are never repaired', () {
      // Date-only values carry no time-of-day evidence.
      final event = DateTime.utc(2026, 10, 6);
      final reference = event.subtract(_ist);
      expect(
        isLegacyOffsetShiftedEvent(
          event: event,
          reference: reference,
          offset: _ist,
        ),
        isFalse,
      );
    });

    test('no blanket one-day subtraction (2 days off untouched)', () {
      final reference = DateTime.utc(2026, 10, 5, 15, 5, 12);
      final event = reference.add(const Duration(days: 2));
      expect(
        isLegacyOffsetShiftedEvent(
          event: event,
          reference: reference,
          offset: _ist,
        ),
        isFalse,
      );
    });

    test('earlier events are untouched', () {
      final reference = DateTime.utc(2026, 10, 5, 15, 5, 12);
      final event = reference.subtract(const Duration(hours: 1));
      expect(
        isLegacyOffsetShiftedEvent(
          event: event,
          reference: reference,
          offset: _ist,
        ),
        isFalse,
      );
    });

    test('UTC-zone devices never repair (offset zero)', () {
      final reference = DateTime.utc(2026, 10, 5, 15, 5, 12);
      expect(
        isLegacyOffsetShiftedEvent(
          event: reference,
          reference: reference,
          offset: Duration.zero,
        ),
        isFalse,
      );
    });

    test('negative-offset zones work symmetrically', () {
      // 5 Oct 20:35 EST (= 6 Oct 01:35 UTC) stored as 20:35 UTC.
      final reference = DateTime.utc(2026, 10, 6, 1, 35, 12);
      final event = DateTime.utc(2026, 10, 5, 20, 35, 12);
      expect(
        isLegacyOffsetShiftedEvent(
          event: event,
          reference: reference,
          offset: _est,
        ),
        isTrue,
      );
      expect(
        repairLegacyShiftedEvent(event: event, offset: _est),
        reference,
      );
    });

    test('skew beyond tolerance is preserved', () {
      final reference = DateTime.utc(2026, 10, 5, 15, 5, 12);
      final event = reference.add(_ist).add(const Duration(seconds: 61));
      expect(
        isLegacyOffsetShiftedEvent(
          event: event,
          reference: reference,
          offset: _ist,
        ),
        isFalse,
      );
    });

    test('repaired 5 Oct instant keeps its 5 Oct calendar walls', () {
      final reference = DateTime.utc(2026, 10, 5, 15, 5, 12);
      final event = DateTime.utc(2026, 10, 5, 20, 35, 12);
      final repaired = repairLegacyShiftedEvent(event: event, offset: _ist);
      expect((repaired.year, repaired.month, repaired.day), (2026, 10, 5));
      expect(repaired, reference);
    });
  });

  group('repairLegacyFillUpTimestamps (persisted source)', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() => db.close());

    Future<void> seedMetrics(String owner) =>
        db.into(db.riderMetrics).insert(
              RiderMetricsCompanion.insert(
                ownerUid: owner,
                updatedAt: DateTime.utc(2026, 10, 5),
              ),
            );

    Future<void> seedFillUp({
      required String id,
      required DateTime timestamp,
      required DateTime updatedAt,
      String? bikeId = 'B',
    }) =>
        db.into(db.fillUps).insert(
              FillUpsCompanion.insert(
                id: id,
                bikeId: Value(bikeId),
                timestamp: timestamp,
                litres: 5.0,
                odometerKm: 900,
                updatedAt: updatedAt,
              ),
            );

    Future<FillUpRow> row(String id) => (db.select(db.fillUps)
          ..where((t) => t.id.equals(id)))
        .getSingle();

    test('repairs the corrupted row and re-queues it for sync', () async {
      await seedMetrics('u');
      final reference = DateTime.utc(2026, 10, 5, 15, 5, 12);
      await seedFillUp(
        id: 'bad',
        timestamp: reference.add(_ist),
        updatedAt: reference,
      );

      final fixed = await repairLegacyFillUpTimestamps(
        db,
        zoneOffsetOverride: (_) => _ist,
      );

      expect(fixed, 1);
      expect((await row('bad')).timestamp.millisecondsSinceEpoch,
          reference.millisecondsSinceEpoch);
      final queue = await db.select(db.syncQueueEntries).get();
      expect(queue, hasLength(1));
      expect(queue.single.entityId, 'bad');
      expect(queue.single.entityType, 'fill_up');
      expect(queue.single.syncStatus, 'pending');
      expect(queue.single.parentPath, 'users/u/bikes/B');

      // Idempotent: a second pass repairs nothing.
      expect(
        await repairLegacyFillUpTimestamps(
          db,
          zoneOffsetOverride: (_) => _ist,
        ),
        0,
      );
    });

    test('valid, midnight, and far-future rows are preserved', () async {
      await seedMetrics('u');
      final at = DateTime.utc(2026, 10, 5, 15, 5, 12);
      await seedFillUp(id: 'good', timestamp: at, updatedAt: at);
      await seedFillUp(
        id: 'midnight',
        timestamp: DateTime.utc(2026, 10, 6),
        updatedAt: DateTime.utc(2026, 10, 5, 18, 30),
      );
      await seedFillUp(
        id: 'future',
        timestamp: at.add(const Duration(days: 2)),
        updatedAt: at,
      );

      expect(
        await repairLegacyFillUpTimestamps(
          db,
          zoneOffsetOverride: (_) => _ist,
        ),
        0,
      );
      expect((await row('good')).timestamp.millisecondsSinceEpoch,
          at.millisecondsSinceEpoch);
      expect(
        (await row('midnight')).timestamp.millisecondsSinceEpoch,
        DateTime.utc(2026, 10, 6).millisecondsSinceEpoch,
      );
      expect(
        await db.select(db.syncQueueEntries).get(),
        isEmpty,
      );
    });

    test('unattributed rows repair locally without re-queue', () async {
      await seedMetrics('u');
      final reference = DateTime.utc(2026, 10, 5, 15, 5, 12);
      await seedFillUp(
        id: 'orphan',
        timestamp: reference.add(_ist),
        updatedAt: reference,
        bikeId: null,
      );

      expect(
        await repairLegacyFillUpTimestamps(
          db,
          zoneOffsetOverride: (_) => _ist,
        ),
        1,
      );
      expect((await row('orphan')).timestamp.millisecondsSinceEpoch,
          reference.millisecondsSinceEpoch);
      expect(await db.select(db.syncQueueEntries).get(), isEmpty);
    });

    test('existing queue entries are never duplicated or resurrected',
        () async {
      await seedMetrics('u');
      final reference = DateTime.utc(2026, 10, 5, 15, 5, 12);
      await seedFillUp(
        id: 'queued',
        timestamp: reference.add(_ist),
        updatedAt: reference,
      );
      await seedFillUp(
        id: 'failed',
        timestamp: reference.add(_ist),
        updatedAt: reference,
      );
      final now = DateTime.utc(2026, 10, 5);
      await db.into(db.syncQueueEntries).insert(
            SyncQueueEntriesCompanion.insert(
              ownerUid: 'u',
              entityType: 'fill_up',
              entityId: 'queued',
              parentPath: 'users/u/bikes/B',
              operation: 'create',
              syncStatus: 'pending',
              createdAt: now,
            ),
          );
      await db.into(db.syncQueueEntries).insert(
            SyncQueueEntriesCompanion.insert(
              ownerUid: 'u',
              entityType: 'fill_up',
              entityId: 'failed',
              parentPath: 'users/u/bikes/B',
              operation: 'create',
              syncStatus: 'failed',
              createdAt: now,
            ),
          );

      expect(
        await repairLegacyFillUpTimestamps(
          db,
          zoneOffsetOverride: (_) => _ist,
        ),
        2,
      );
      expect((await row('queued')).timestamp.millisecondsSinceEpoch,
          reference.millisecondsSinceEpoch);
      expect((await row('failed')).timestamp.millisecondsSinceEpoch,
          reference.millisecondsSinceEpoch);
      // Still exactly the two original entries: no duplicate pending, no
      // resurrection of the terminal failure.
      final queue = await db.select(db.syncQueueEntries).get();
      expect(queue, hasLength(2));
      expect(
        queue.where((e) => e.syncStatus == 'pending'),
        hasLength(1),
      );
    });
  });
}
