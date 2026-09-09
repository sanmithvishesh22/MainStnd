// T-201 Slice 3 — SyncQueueProcessor tests.
//
// All tests use an in-memory Drift database and a stub SyncWriter.
// No Firestore, no network.

import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/sync/sync_queue_processor.dart';
import 'package:mainstnd/features/fuel/data/fill_up_repository.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';
import 'package:uuid/uuid.dart';

void main() {
  late AppDatabase db;
  late List<({String path, Map<String, dynamic> data})> writeCalls;
  late SyncQueueProcessor processor;

  SyncWriter stubWriter() => (path, data) async {
    writeCalls.add((path: path, data: data));
  };

  SyncWriter failingWriter(String reason) => (_, __) async {
    throw Exception(reason);
  };

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    writeCalls = [];
    processor = SyncQueueProcessor(db, stubWriter());
  });

  tearDown(() => db.close());

  Future<void> seedFillUp({required String ownerUid, required String bikeId}) {
    final repo = FillUpRepository(db);
    return repo.create(
      fillUp: FillUp(
        id: const Uuid().v4(),
        timestamp: DateTime(2026, 9, 9, 10),
        litres: 12.0,
        odometerKm: 6000,
        isFullTank: true,
      ),
      bikeId: bikeId,
      ownerUid: ownerUid,
    );
  }

  test('processPending pushes fill_up and rider_metrics, clears queue', () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
    await processor.processPending('uid-1');

    expect(writeCalls, hasLength(2));
    final types = writeCalls.map((c) => c.path).toList();
    expect(types.any((p) => p.contains('/fillUps/')), isTrue);
    expect(types.any((p) => p.contains('/riderMetrics/')), isTrue);

    final queueRows = await db.select(db.syncQueueEntries).get();
    expect(queueRows, isEmpty);
  });

  test('successful push clears pendingSync on the FillUp row', () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
    await processor.processPending('uid-1');

    final fillUps = await db.select(db.fillUps).get();
    expect(fillUps.first.pendingSync, isFalse);
  });

  test('failing push marks entry as failed and increments retryCount', () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');

    final failProcessor = SyncQueueProcessor(db, failingWriter('network down'));
    await failProcessor.processPending('uid-1');

    final entries = await db.select(db.syncQueueEntries).get();
    for (final e in entries) {
      expect(e.syncStatus, 'failed');
      expect(e.retryCount, 1);
      expect(e.errorReason, isNotNull);
      expect(e.lastAttemptedAt, isNotNull);
    }
  });

  test('failed entry within backoff window is skipped', () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');

    // First pass: all fail.
    final failProcessor = SyncQueueProcessor(db, failingWriter('timeout'));
    await failProcessor.processPending('uid-1');

    // Second pass: successes would write, but entries should be skipped
    // because retryCount == 1 requires waiting 30 s from lastAttemptedAt.
    // Since lastAttemptedAt was set moments ago, the backoff window is active.
    await processor.processPending('uid-1');
    expect(writeCalls, isEmpty);
  });

  test('processPending ignores entries from other owners', () async {
    await seedFillUp(ownerUid: 'uid-other', bikeId: 'bike-x');
    await processor.processPending('uid-1');
    expect(writeCalls, isEmpty);
  });

  test('fill_up Firestore path includes parentPath and fillUps sub-collection',
      () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-99');
    await processor.processPending('uid-1');

    final fillUpCall = writeCalls.firstWhere(
      (c) => c.path.contains('/fillUps/'),
    );
    expect(fillUpCall.path, startsWith('users/uid-1/bikes/bike-99/fillUps/'));
  });

  test('rider_metrics payload contains fillUpsLogged', () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
    await processor.processPending('uid-1');

    final metricsCall = writeCalls.firstWhere(
      (c) => c.path.contains('/riderMetrics/'),
    );
    expect(metricsCall.data['fillUpsLogged'], 1);
  });
}
