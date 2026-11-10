// T-203 — SyncQueueRepository.failedCount tests (D3).
//
// In-memory Drift, no Firestore. Proves the terminal-failure count is
// owner-scoped, spans all entity types, excludes still-retrying (pending)
// rows, is derived from the typed status (never a string parse), reacts to
// new failures, and drops to zero when rider data is wiped.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/sync/sync_queue_repository.dart';
import 'package:uuid/uuid.dart';

void main() {
  late AppDatabase db;
  late SyncQueueRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = SyncQueueRepository(db);
  });

  tearDown(() => db.close());

  Future<void> insertEntry({
    required String ownerUid,
    required String syncStatus,
    String entityType = 'fill_up',
  }) {
    return db.into(db.syncQueueEntries).insert(
          SyncQueueEntriesCompanion.insert(
            ownerUid: ownerUid,
            entityType: entityType,
            entityId: const Uuid().v4(),
            parentPath: 'users/$ownerUid',
            operation: 'create',
            syncStatus: syncStatus,
            createdAt: DateTime.now(),
          ),
        );
  }

  test('counts only terminal failed rows, ignoring pending ones', () async {
    await insertEntry(ownerUid: 'uid-1', syncStatus: 'failed');
    await insertEntry(ownerUid: 'uid-1', syncStatus: 'failed');
    await insertEntry(ownerUid: 'uid-1', syncStatus: 'pending');

    expect(await repo.failedCount('uid-1').first, 2);
  });

  test('is empty when the rider has no failed rows', () async {
    await insertEntry(ownerUid: 'uid-1', syncStatus: 'pending');
    expect(await repo.failedCount('uid-1').first, 0);
  });

  test('spans all entity types', () async {
    await insertEntry(
        ownerUid: 'uid-1', syncStatus: 'failed', entityType: 'fill_up');
    await insertEntry(
        ownerUid: 'uid-1', syncStatus: 'failed', entityType: 'rider_metrics');

    expect(await repo.failedCount('uid-1').first, 2);
  });

  test('is owner-scoped: one rider never sees another rider failures', () async {
    await insertEntry(ownerUid: 'uid-1', syncStatus: 'failed');
    await insertEntry(ownerUid: 'uid-2', syncStatus: 'failed');
    await insertEntry(ownerUid: 'uid-2', syncStatus: 'failed');

    expect(await repo.failedCount('uid-1').first, 1);
    expect(await repo.failedCount('uid-2').first, 2);
  });

  test('re-emits when a new failure is recorded', () async {
    final emissions = <int>[];
    final sub = repo.failedCount('uid-1').listen(emissions.add);

    await pumpEventQueue();
    await insertEntry(ownerUid: 'uid-1', syncStatus: 'failed');
    await pumpEventQueue();

    await sub.cancel();
    expect(emissions.first, 0);
    expect(emissions.last, 1);
  });

  test('drops to zero after rider data is wiped (clearRiderData)', () async {
    await insertEntry(ownerUid: 'uid-1', syncStatus: 'failed');
    expect(await repo.failedCount('uid-1').first, 1);

    // clearRiderData assumes the caller holds the rider-write mutex.
    await db.runRiderWrite(() => db.clearRiderData(ownerUid: 'uid-1'));

    expect(await repo.failedCount('uid-1').first, 0);
  });

  group('orphanedPendingCount', () {
    test('counts only other-owner pending rows', () async {
      await insertEntry(ownerUid: 'uid-2', syncStatus: 'pending');
      await insertEntry(
          ownerUid: 'uid-2', syncStatus: 'pending', entityType: 'ride');
      // Own pending rows are the drain's own business, not orphans.
      await insertEntry(ownerUid: 'uid-1', syncStatus: 'pending');
      // Terminal rows belong to failedCount's contract, never here.
      await insertEntry(ownerUid: 'uid-2', syncStatus: 'failed');

      expect(await repo.orphanedPendingCount('uid-1').first, 2);
      // uid-1's own pending row is uid-2's orphan in turn.
      expect(await repo.orphanedPendingCount('uid-2').first, 1);
    });

    test('is zero when every pending row is mine', () async {
      await insertEntry(ownerUid: 'uid-1', syncStatus: 'pending');

      expect(await repo.orphanedPendingCount('uid-1').first, 0);
    });

    test('re-emits when an orphaned row is recorded', () async {
      final emissions = <int>[];
      final sub = repo.orphanedPendingCount('uid-1').listen(emissions.add);

      await pumpEventQueue();
      await insertEntry(ownerUid: 'uid-2', syncStatus: 'pending');
      await pumpEventQueue();

      await sub.cancel();
      expect(emissions.first, 0);
      expect(emissions.last, 1);
    });
  });
}
