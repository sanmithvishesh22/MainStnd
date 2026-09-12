// T-201 Slice 3 — SyncQueueProcessor tests.
//
// All tests use an in-memory Drift database and a stub SyncWriter.
// No Firestore, no network.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/sync/sync_failure.dart';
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

  SyncWriter failingWriter(String reason) => (ignoredPath, ignoredData) async {
    throw Exception(reason);
  };

  // A writer that throws an already-classified typed failure, i.e. what the
  // Firestore edge (firestore_sync_writer.dart) produces in production.
  SyncWriter classifiedWriter(SyncFailureCode code) =>
      (ignoredPath, ignoredData) async {
    throw SyncFailure(code);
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

  test(
      'an unclassified push error is RETRYABLE: entry stays pending, retryCount++',
      () async {
    // Semantic change (T-203 D4): before T-203 any thrown Exception marked the
    // row 'failed'. Now only a permanent SyncFailure is terminal; a generic
    // exception (or an unrecognised error) is retryable, so the row stays
    // 'pending' and will be retried after backoff. retryCount still increments.
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');

    final failProcessor = SyncQueueProcessor(db, failingWriter('network down'));
    await failProcessor.processPending('uid-1');

    final entries = await db.select(db.syncQueueEntries).get();
    expect(entries, isNotEmpty);
    for (final e in entries) {
      expect(e.syncStatus, 'pending');
      expect(e.retryCount, 1);
      expect(e.errorReason, isNotNull);
      expect(e.lastAttemptedAt, isNotNull);
      expect(e.failureCode, isNull); // no terminal classification while retrying
    }
  });

  test(
      'a permanent permission-denied failure moves the entry to failed with a '
      'typed code, leaving the local entity untouched', () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');

    final proc = SyncQueueProcessor(
      db,
      classifiedWriter(SyncFailureCode.permissionDenied),
    );
    await proc.processPending('uid-1');

    final entries = await db.select(db.syncQueueEntries).get();
    expect(entries, isNotEmpty);
    for (final e in entries) {
      expect(e.syncStatus, 'failed');
      expect(e.failureCode, SyncFailureCode.permissionDenied);
      expect(e.retryCount, 1);
      expect(e.lastAttemptedAt, isNotNull);
      expect(e.errorReason, isNotNull);
    }

    // A rejected push must never destroy the rider local data.
    final fillUps = await db.select(db.fillUps).get();
    expect(fillUps, hasLength(1));
    expect(fillUps.first.pendingSync, isTrue);

    // Including the counter: the metrics entry is terminally failed, but the
    // local rider_metrics row it was carrying is left exactly as it was.
    final metricsEntry =
        entries.singleWhere((e) => e.entityType == 'rider_metrics');
    expect(metricsEntry.syncStatus, 'failed');
    expect(metricsEntry.failureCode, SyncFailureCode.permissionDenied);

    final metrics = await db.select(db.riderMetrics).get();
    expect(metrics, hasLength(1));
    expect(metrics.single.ownerUid, 'uid-1');
    expect(metrics.single.fillUpsLogged, 1);
  });

  test('an invalid-argument failure is permanent and stores its own typed code',
      () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');

    final proc = SyncQueueProcessor(
      db,
      classifiedWriter(SyncFailureCode.invalidArgument),
    );
    await proc.processPending('uid-1');

    final entries = await db.select(db.syncQueueEntries).get();
    for (final e in entries) {
      expect(e.syncStatus, 'failed');
      expect(e.failureCode, SyncFailureCode.invalidArgument);
    }
  });

  test('the failed reason is a typed enum, distinct from the raw errorReason',
      () async {
    // The ticket requires the failure be distinguishable WITHOUT string
    // matching: consumers switch on the typed failureCode; errorReason holds
    // the raw text for the log only.
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
    await SyncQueueProcessor(db, classifiedWriter(SyncFailureCode.permissionDenied))
        .processPending('uid-1');

    final e = (await db.select(db.syncQueueEntries).get()).first;
    expect(e.failureCode, isA<SyncFailureCode>());
    expect(e.failureCode!.isPermanent, isTrue);
    expect(e.errorReason, isNotNull);
  });

  test('a permanently failed entry is terminal: a later pass never re-attempts it',
      () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');

    await SyncQueueProcessor(db, classifiedWriter(SyncFailureCode.permissionDenied))
        .processPending('uid-1');

    // Second pass with the success stub writer: 'failed' rows are not selected.
    await processor.processPending('uid-1');
    expect(writeCalls, isEmpty);

    final entries = await db.select(db.syncQueueEntries).get();
    for (final e in entries) {
      expect(e.syncStatus, 'failed');
      expect(e.retryCount, 1); // not incremented again — never re-attempted
    }
  });

  test('a retrying (pending) entry within its backoff window is skipped',
      () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');

    // First pass: transient (retryable) failure -> entries stay pending with
    // retryCount 1 and lastAttemptedAt set moments ago.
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

  test('rider_metrics is written to the exact rider-owned metrics path',
      () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
    await processor.processPending('uid-1');

    // Selected by payload shape, not by path, so the path itself is the thing
    // under assertion: users/{uid}/riderMetrics/{uid}. Only the metrics payload
    // carries fillUpsLogged (the fill_up payload has no such key).
    final metricsCall = writeCalls.singleWhere(
      (c) => c.data.containsKey('fillUpsLogged'),
    );
    expect(metricsCall.path, 'users/uid-1/riderMetrics/uid-1');
    expect(metricsCall.data['fillUpsLogged'], 1);
  });
}
