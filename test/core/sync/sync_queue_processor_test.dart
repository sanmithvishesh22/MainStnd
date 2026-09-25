// T-201 Slice 3 — SyncQueueProcessor tests.
//
// All tests use an in-memory Drift database and a stub SyncWriter.
// No Firestore, no network.

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/sync/backend_sync_writer.dart';
import 'package:mainstnd/core/sync/sync_failure.dart';
import 'package:mainstnd/core/sync/sync_queue_processor.dart';
import 'package:mainstnd/features/fuel/data/fill_up_repository.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';
import 'package:uuid/uuid.dart';

void main() {
  late AppDatabase db;
  late List<({String path, Map<String, dynamic> data})> writeCalls;
  late SyncQueueProcessor processor;

  // When set, a write blocks on this gate after recording — used to force two
  // passes to overlap deterministically for the single-flight tests (T-201 D5).
  Completer<void>? gate;

  SyncWriter stubWriter() => (path, data) async {
    writeCalls.add((path: path, data: data));
  };

  SyncWriter gatedWriter() => (path, data) async {
    writeCalls.add((path: path, data: data));
    if (gate != null) await gate!.future;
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
    gate = null;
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

  test(
    'processPending pushes fill_up and rider_metrics, clears queue',
    () async {
      await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
      await processor.processPending('uid-1');

      expect(writeCalls, hasLength(2));
      final types = writeCalls.map((c) => c.path).toList();
      expect(types.any((p) => p.contains('/fillUps/')), isTrue);
      expect(types.any((p) => p.contains('/riderMetrics/')), isTrue);

      final queueRows = await db.select(db.syncQueueEntries).get();
      expect(queueRows, isEmpty);
    },
  );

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

      final failProcessor = SyncQueueProcessor(
        db,
        failingWriter('network down'),
      );
      await failProcessor.processPending('uid-1');

      final entries = await db.select(db.syncQueueEntries).get();
      expect(entries, isNotEmpty);
      for (final e in entries) {
        expect(e.syncStatus, 'pending');
        expect(e.retryCount, 1);
        expect(e.errorReason, isNotNull);
        expect(e.lastAttemptedAt, isNotNull);
        expect(
          e.failureCode,
          isNull,
        ); // no terminal classification while retrying
      }
    },
  );

  test('a permanent permission-denied failure moves the entry to failed with a '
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
    final metricsEntry = entries.singleWhere(
      (e) => e.entityType == 'rider_metrics',
    );
    expect(metricsEntry.syncStatus, 'failed');
    expect(metricsEntry.failureCode, SyncFailureCode.permissionDenied);

    final metrics = await db.select(db.riderMetrics).get();
    expect(metrics, hasLength(1));
    expect(metrics.single.ownerUid, 'uid-1');
    expect(metrics.single.fillUpsLogged, 1);
  });

  test(
    'an invalid-argument failure is permanent and stores its own typed code',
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
    },
  );

  test(
    'the failed reason is a typed enum, distinct from the raw errorReason',
    () async {
      // The ticket requires the failure be distinguishable WITHOUT string
      // matching: consumers switch on the typed failureCode; errorReason holds
      // the raw text for the log only.
      await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
      await SyncQueueProcessor(
        db,
        classifiedWriter(SyncFailureCode.permissionDenied),
      ).processPending('uid-1');

      final e = (await db.select(db.syncQueueEntries).get()).first;
      expect(e.failureCode, isA<SyncFailureCode>());
      expect(e.failureCode!.isPermanent, isTrue);
      expect(e.errorReason, isNotNull);
    },
  );

  test(
    'a permanently failed entry is terminal: a later pass never re-attempts it',
    () async {
      await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');

      await SyncQueueProcessor(
        db,
        classifiedWriter(SyncFailureCode.permissionDenied),
      ).processPending('uid-1');

      // Second pass with the success stub writer: 'failed' rows are not selected.
      await processor.processPending('uid-1');
      expect(writeCalls, isEmpty);

      final entries = await db.select(db.syncQueueEntries).get();
      for (final e in entries) {
        expect(e.syncStatus, 'failed');
        expect(e.retryCount, 1); // not incremented again — never re-attempted
      }
    },
  );

  test(
    'a retrying (pending) entry within its backoff window is skipped',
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
    },
  );

  test('processPending ignores entries from other owners', () async {
    await seedFillUp(ownerUid: 'uid-other', bikeId: 'bike-x');
    await processor.processPending('uid-1');
    expect(writeCalls, isEmpty);
  });

  test(
    'fill_up Firestore path includes parentPath and fillUps sub-collection',
    () async {
      await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-99');
      await processor.processPending('uid-1');

      final fillUpCall = writeCalls.firstWhere(
        (c) => c.path.contains('/fillUps/'),
      );
      expect(fillUpCall.path, startsWith('users/uid-1/bikes/bike-99/fillUps/'));
    },
  );

  test(
    'rider_metrics is written to the exact rider-owned metrics path',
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
    },
  );

  // ---- T-201 single-flight per ownerUid (D5) ----

  test('7. two concurrent passes for one uid run exactly one pass', () async {
    // seedFillUp enqueues 2 entries (fill_up + rider_metrics). One pass => 2
    // writes; a second pass would re-select the same pending rows => 4.
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
    gate = Completer<void>();
    final p = SyncQueueProcessor(db, gatedWriter());

    final f1 = p.processPending('uid-1');
    final f2 = p.processPending('uid-1');
    gate!.complete();
    await Future.wait([f1, f2]);

    expect(writeCalls, hasLength(2));
  });

  test('8. a concurrent same-uid call joins the in-flight Future', () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
    gate = Completer<void>();
    final p = SyncQueueProcessor(db, gatedWriter());

    final f1 = p.processPending('uid-1');
    final f2 = p.processPending('uid-1');
    expect(identical(f1, f2), isTrue);

    gate!.complete();
    await Future.wait([f1, f2]);
  });

  test('9. after a pass completes, a later call runs a fresh pass', () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
    final p = SyncQueueProcessor(db, stubWriter());

    await p.processPending('uid-1'); // pass 1: 2 writes, queue cleared
    expect(writeCalls, hasLength(2));

    await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-2'); // new work
    await p.processPending('uid-1'); // fresh pass (not a stale join)
    expect(writeCalls.length, greaterThan(2));
  });

  test(
    '10/11. a thrown pass clears the in-flight entry so a later call runs again',
    () async {
      await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
      var passes = 0;
      // A non-Exception Error is not caught inside _processEntry, so the whole
      // pass throws — exercising the whenComplete cleanup on the error path.
      final p = SyncQueueProcessor(db, (ignoredPath, ignoredData) async {
        passes++;
        throw StateError('boom');
      });

      await expectLater(p.processPending('uid-1'), throwsA(isA<StateError>()));
      expect(passes, 1);
      // If the entry had leaked it would return the same completed-with-error
      // Future and never invoke the writer again; passes==2 proves a fresh pass.
      await expectLater(p.processPending('uid-1'), throwsA(isA<StateError>()));
      expect(passes, 2);
    },
  );

  test('12. different ownerUids drain independently and do not join', () async {
    await seedFillUp(ownerUid: 'uid-1', bikeId: 'b1');
    await seedFillUp(ownerUid: 'uid-2', bikeId: 'b2');
    gate = Completer<void>();
    final p = SyncQueueProcessor(db, gatedWriter());

    final f1 = p.processPending('uid-1');
    final f2 = p.processPending('uid-2');
    expect(identical(f1, f2), isFalse);

    gate!.complete();
    await Future.wait([f1, f2]);
    expect(writeCalls, hasLength(4)); // 2 entries per owner
  });

  test('an empty queue drains without error and writes nothing (D5)', () async {
    // No seeding: single-flight must not special-case an empty queue.
    await processor.processPending('nobody');
    expect(writeCalls, isEmpty);
  });

  // ---------------------------------------------------------------------------
  // T-301 Slice 2 — backend transport path (D301-B7, D301-1, D301-5)
  //
  // The processor gains an optional BackendSyncWriter. Fake backend responses
  // are served by a real BackendSyncWriter over a stub poster (same fidelity
  // as its own unit tests); the legacy stub proves which path each entry
  // took. No network, no Firebase.
  // ---------------------------------------------------------------------------

  group('T-301 Slice 2 — backend transport path', () {
    // Whole-second stamp: Drift dateTime() columns persist at SQLite
    // second precision (like every other timestamp column), so the fake
    // backend uses a whole-second value and stored==returned exactly.
    final stamped = DateTime.parse('2026-09-17T04:04:17Z');

    BackendSyncWriter backend(
      Future<http.Response> Function(http.BaseRequest) poster,
    ) => BackendSyncWriter(
      config: BackendConfig(
        endpoint: Uri.parse('https://worker.example/sync/write'),
      ),
      tokenProvider: ({bool forceRefresh = false}) async => 'tok',
      poster: poster,
    );

    test(
      'fill_up and rider_metrics go through the backend, not legacy',
      () async {
        await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
        var backendCalls = 0;
        final p = SyncQueueProcessor(
          db,
          stubWriter(),
          backendWriter: backend((req) async {
            backendCalls++;
            final body = jsonDecode((req as http.Request).body);
            return http.Response(
              jsonEncode({
                'success': true,
                'entity': {},
                'updatedAt': '2026-09-17T04:04:17Z',
                'idempotencyKey': (body as Map)['idempotencyKey'],
              }),
              200,
            );
          }),
        );
        await p.processPending('uid-1');

        expect(backendCalls, 2);
        expect(writeCalls, isEmpty, reason: 'legacy writer bypassed');
        expect(await db.select(db.syncQueueEntries).get(), isEmpty);
      },
    );

    test(
      'unknown entityType reaches neither writer (allowlist holds)',
      () async {
        // Future direct-write entities (Bike/profile/ServiceRecord shapes):
        // payload reconstruction already returns null for unknown types, so
        // the rows are skipped before any transport decision. Belt and
        // braces with isBackendRouted: unknown types can never enter the
        // backend.
        for (final type in ['bike', 'service_record']) {
          await db.into(db.syncQueueEntries).insert(
                SyncQueueEntriesCompanion.insert(
                  ownerUid: 'uid-1',
                  entityType: type,
                  entityId: 'entity-9',
                  parentPath: 'users/uid-1',
                  operation: 'create',
                  syncStatus: 'pending',
                  createdAt: DateTime(2026, 9, 9),
                ),
              );
        }
        var backendCalls = 0;
        final p = SyncQueueProcessor(
          db,
          stubWriter(),
          backendWriter: backend((_) => throw StateError('must not be called')),
        );
        await p.processPending('uid-1');

      expect(backendCalls, 0);
      expect(writeCalls, isEmpty);
      // Skipped rows stay pending, untouched.
      expect(await db.select(db.syncQueueEntries).get(), hasLength(2));
      },
    );

    test(
      'backend success applies authoritativeUpdatedAt transactionally',
      () async {
        await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
        final before = (await db.select(db.fillUps).get()).single;
        expect(before.authoritativeUpdatedAt, isNull);

        final p = SyncQueueProcessor(
          db,
          stubWriter(),
          backendWriter: backend((req) async {
            final body = jsonDecode((req as http.Request).body);
            return http.Response(
              jsonEncode({
                'success': true,
                'entity': {},
                'updatedAt': '2026-09-17T04:04:17Z',
                'idempotencyKey': (body as Map)['idempotencyKey'],
              }),
              200,
            );
          }),
        );
        await p.processPending('uid-1');

        final row = (await db.select(db.fillUps).get()).single;
        // All three effects land together...
        expect(row.authoritativeUpdatedAt?.toUtc(), stamped);
        expect(row.pendingSync, isFalse);
        expect(await db.select(db.syncQueueEntries).get(), isEmpty);
        // ...and nothing else moved.
        expect(row.timestamp, before.timestamp);
        expect(row.updatedAt, before.updatedAt);
        expect(row.litres, before.litres);
        expect(row.odometerKm, before.odometerKm);
      },
    );

    test('duplicate backend response is applied and acknowledged', () async {
      await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
      final p = SyncQueueProcessor(
        db,
        stubWriter(),
        backendWriter: backend((req) async {
          final body = jsonDecode((req as http.Request).body);
          return http.Response(
            jsonEncode({
              'success': true,
              'duplicate': true,
              'entity': {},
              'updatedAt': '2026-09-17T04:04:17Z',
              'idempotencyKey': (body as Map)['idempotencyKey'],
            }),
            200,
          );
        }),
      );
      await p.processPending('uid-1');

      final row = (await db.select(db.fillUps).get()).single;
      expect(row.authoritativeUpdatedAt?.toUtc(), stamped);
      expect(await db.select(db.syncQueueEntries).get(), isEmpty);
      // No second local mutation: exactly one fill-up row exists.
      expect(await db.select(db.fillUps).get(), hasLength(1));
    });

    test(
      'rider_metrics backend success acks without storing a timestamp',
      () async {
        await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
        final p = SyncQueueProcessor(
          db,
          stubWriter(),
          backendWriter: backend((req) async {
            final body = jsonDecode((req as http.Request).body);
            return http.Response(
              jsonEncode({
                'success': true,
                'entity': {},
                'updatedAt': '2026-09-17T04:04:17Z',
                'idempotencyKey': (body as Map)['idempotencyKey'],
              }),
              200,
            );
          }),
        );
        await p.processPending('uid-1');

        // Both rows drained; metrics keeps its device-clock updatedAt (D301-5:
        // derived locally, never an LWW source) — no authoritative column,
        // no overwrite.
        expect(await db.select(db.syncQueueEntries).get(), isEmpty);
        final metrics = (await db.select(db.riderMetrics).get()).single;
        expect(metrics.fillUpsLogged, 1);
      },
    );

    test('backend failure leaves queue pending with no timestamp', () async {
      await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
      final p = SyncQueueProcessor(
        db,
        stubWriter(),
        backendWriter: backend(
          (_) async => throw SyncFailure(
            SyncFailureCode.unavailable,
            detail: 'backend down',
          ),
        ),
      );
      await p.processPending('uid-1');

      final entries = await db.select(db.syncQueueEntries).get();
      expect(entries, hasLength(2));
      for (final e in entries) {
        expect(e.syncStatus, 'pending');
        expect(e.retryCount, 1);
      }
      final row = (await db.select(db.fillUps).get()).single;
      expect(row.authoritativeUpdatedAt, isNull);
      expect(row.pendingSync, isTrue);
    });

    test('backend terminal failure moves the row to failed', () async {
      await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
      final p = SyncQueueProcessor(
        db,
        stubWriter(),
        backendWriter: backend(
          (_) async => throw const SyncFailure(
            SyncFailureCode.permissionDenied,
            detail: 'second 401',
          ),
        ),
      );
      await p.processPending('uid-1');

      final entries = await db.select(db.syncQueueEntries).get();
      expect(entries, hasLength(2));
      for (final e in entries) {
        expect(e.syncStatus, 'failed');
        expect(e.failureCode, SyncFailureCode.permissionDenied);
      }
      // Terminal rows are never re-selected: a second pass writes nothing.
      var backendCalls = 0;
      final p2 = SyncQueueProcessor(
        db,
        stubWriter(),
        backendWriter: backend((_) => throw StateError('must not be called')),
      );
      await p2.processPending('uid-1');
      expect(backendCalls, 0);
    });

    test('offline then reconnect drains through the backend', () async {
      await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
      var online = false;
      final p = SyncQueueProcessor(
        db,
        stubWriter(),
        backendWriter: backend((req) async {
          if (!online) throw const SocketExceptionOffline();
          final body = jsonDecode((req as http.Request).body);
          return http.Response(
            jsonEncode({
              'success': true,
              'entity': {},
              'updatedAt': '2026-09-17T04:04:17Z',
              'idempotencyKey': (body as Map)['idempotencyKey'],
            }),
            200,
          );
        }),
      );
      await p.processPending('uid-1');
      expect(await db.select(db.syncQueueEntries).get(), hasLength(2));

      online = true;
      // The failed pass armed the 30s backoff; move past it the same way
      // the existing backoff tests do (backdate lastAttemptedAt).
      await (db.update(db.syncQueueEntries)).write(
        SyncQueueEntriesCompanion(lastAttemptedAt: Value(DateTime(2026, 9, 9))),
      );
      await p.processPending('uid-1');
      expect(await db.select(db.syncQueueEntries).get(), isEmpty);
      final row = (await db.select(db.fillUps).get()).single;
      expect(row.authoritativeUpdatedAt?.toUtc(), stamped);
    });
  });
  group('T-303 Slice 1 — auth-revocation halt', _t303Slice1Body);
  group('T-303 Slice 2 — durable halt marker', _t303Slice2Body);
}

class SocketExceptionOffline implements Exception {
  const SocketExceptionOffline();
  @override
  String toString() => 'SocketException: offline (test)';
}

// ---------------------------------------------------------------------------
// T-303 Slice 1 — auth-revocation halt signal + owner drain gate.
// ---------------------------------------------------------------------------

/// Builds a processor whose backend transport is fully scripted:
/// [posterFn] serves every HTTP call (mutable per test), [tokenValue]
/// answers the token provider, [postCalls] counts backend attempts.
SyncQueueProcessor backendProcessor(
  AppDatabase db, {
  required Future<http.Response> Function(http.BaseRequest) posterFn,
  required String? tokenValue,
  required List<http.BaseRequest> postCalls,
}) => SyncQueueProcessor(
  db,
  (path, data) async {},
  backendWriter: BackendSyncWriter(
    config: BackendConfig(endpoint: Uri.parse('https://test.invalid/sync')),
    tokenProvider: ({bool forceRefresh = false}) async => tokenValue,
    poster: (req) async {
      postCalls.add(req);
      return posterFn(req);
    },
  ),
);

/// Success body echoing the request's idempotencyKey (the writer rejects
/// mismatches as protocol failures, so fakes must round-trip it).
Future<http.Response> okEcho(http.BaseRequest req) async {
  final body = jsonDecode((req as http.Request).body) as Map<String, dynamic>;
  return http.Response(
    jsonEncode({
      'success': true,
      'updatedAt': '2026-09-10T10:00:00.000Z',
      'idempotencyKey': body['idempotencyKey'].toString(),
    }),
    200,
  );
}

Future<List<SyncQueueEntryRow>> queueRows(AppDatabase db) =>
    db.select(db.syncQueueEntries).get();

void _t303Slice1Body() {
  late AppDatabase db;
  late List<http.BaseRequest> postCalls;
  late String? tokenValue;
  late Future<http.Response> Function(http.BaseRequest) posterFn;
  late SyncQueueProcessor processor;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    postCalls = [];
    tokenValue = 'tok';
    posterFn = (_) async => http.Response('unauthorized', 401);
    processor = backendProcessor(
      db,
      posterFn: (req) => posterFn(req),
      tokenValue: tokenValue,
      postCalls: postCalls,
    );
  });

  // NOTE: tokenValue is read at setUp time by the closure above; tests that
  // need a different token rebuild the processor after changing it.
  SyncQueueProcessor rebuild() {
    processor = backendProcessor(
      db,
      posterFn: (req) => posterFn(req),
      tokenValue: tokenValue,
      postCalls: postCalls,
    );
    return processor;
  }

  tearDown(() => db.close());

  Future<void> seedA() => FillUpRepository(db).create(
    fillUp: FillUp(
      id: const Uuid().v4(),
      timestamp: DateTime(2026, 9, 9, 10),
      litres: 12.0,
      odometerKm: 6000,
      isFullTank: true,
    ),
    bikeId: 'bike-1',
    ownerUid: 'uid-A',
  );

  Future<void> seedB() => FillUpRepository(db).create(
    fillUp: FillUp(
      id: const Uuid().v4(),
      timestamp: DateTime(2026, 9, 9, 11),
      litres: 8.0,
      odometerKm: 6100,
      isFullTank: true,
    ),
    bikeId: 'bike-2',
    ownerUid: 'uid-B',
  );

  test('first 401 then success pushes normally, no halt', () async {
    await seedA();
    var calls = 0;
    posterFn = (req) async {
      calls++;
      return calls > 1 ? okEcho(req) : http.Response('unauthorized', 401);
    };

    await processor.processPending('uid-A');

    expect(processor.isAuthHalted('uid-A'), isFalse);
    expect(await queueRows(db), isEmpty);
    expect((await db.select(db.fillUps).get()).single.pendingSync, isFalse);
  });

  test(
    'second 401 halts owner drain; later rows get zero backend calls',
    () async {
      await seedA();
      await seedA(); // 3 pending rows (2 fill_up + 1 coalesced rider_metrics)
      expect(await queueRows(db), hasLength(3));

      await processor.processPending('uid-A');

      // Entry 1 cost exactly POST + refresh-retry; entries 2-3 were never sent.
      expect(postCalls, hasLength(2));
      expect(processor.isAuthHalted('uid-A'), isTrue);
      // Every row resumable: still pending, counters frozen, nothing recorded.
      final rows = await queueRows(db);
      expect(rows, hasLength(3));
      for (final r in rows) {
        expect(r.syncStatus, 'pending');
        expect(r.retryCount, 0);
        expect(r.lastAttemptedAt, isNull);
        expect(r.failureCode, isNull);
        expect(r.errorReason, isNull);
      }
      // No data loss anywhere.
      expect(await db.select(db.fillUps).get(), hasLength(2));
      expect(await db.select(db.riderMetrics).get(), hasLength(1));
      expect(await db.select(db.syncWatermarks).get(), isEmpty);
      expect(await db.select(db.syncConflicts).get(), isEmpty);
    },
  );

  test(
    'halted owner short-circuits later passes; concurrent triggers join',
    () async {
      await seedA();
      await processor.processPending('uid-A');
      expect(processor.isAuthHalted('uid-A'), isTrue);
      final callsAfterHalt = postCalls.length;

      await Future.wait([
        processor.processPending('uid-A'),
        processor.processPending('uid-A'),
      ]);

      expect(postCalls.length, callsAfterHalt);
      expect(await queueRows(db), isNotEmpty);
    },
  );

  test('owner A halt does not halt owner B', () async {
    await seedA();
    await seedB();
    await processor.processPending('uid-A');
    expect(processor.isAuthHalted('uid-A'), isTrue);
    expect(processor.isAuthHalted('uid-B'), isFalse);

    posterFn = okEcho;
    await processor.processPending('uid-B');

    // B drained fully while A's rows sit pending and untouched.
    final rows = await queueRows(db);
    expect(rows.map((r) => r.ownerUid).toSet(), {'uid-A'});
    for (final r in rows) {
      expect(r.syncStatus, 'pending');
      expect(r.retryCount, 0);
    }
    expect(processor.isAuthHalted('uid-A'), isTrue);
  });

  test(
    'genuine 403 stays terminal per row, drain continues, no halt',
    () async {
      await seedA(); // 2 rows (fill_up + rider_metrics)
      posterFn = (_) async => http.Response('forbidden', 403);

      await processor.processPending('uid-A');

      // Both rows attempted once each, no refresh retries, every row
      // terminal — established T-301 semantics.
      expect(postCalls, hasLength(2));
      expect(processor.isAuthHalted('uid-A'), isFalse);
      final rows = await queueRows(db);
      expect(rows, hasLength(2));
      for (final r in rows) {
        expect(r.syncStatus, 'failed');
        expect(r.failureCode, SyncFailureCode.permissionDenied);
      }
    },
  );

  test('genuine 400 stays terminal invalidArgument, no halt', () async {
    await seedA();
    posterFn = (_) async => http.Response('bad', 400);

    await processor.processPending('uid-A');

    expect(processor.isAuthHalted('uid-A'), isFalse);
    final rows = await queueRows(db);
    expect(rows, hasLength(2));
    for (final r in rows) {
      expect(r.syncStatus, 'failed');
      expect(r.failureCode, SyncFailureCode.invalidArgument);
    }
  });

  test(
    'null token during signed-in drain halts with zero HTTP calls',
    () async {
      await seedA();
      tokenValue = null;
      rebuild();

      await processor.processPending('uid-A');

      expect(postCalls, isEmpty);
      expect(processor.isAuthHalted('uid-A'), isTrue);
      final rows = await queueRows(db);
      expect(rows, hasLength(2));
      for (final r in rows) {
        expect(r.syncStatus, 'pending');
        expect(r.retryCount, 0);
      }
      expect(await db.select(db.fillUps).get(), hasLength(1));
    },
  );
}

// ---------------------------------------------------------------------------
// T-303 Slice 2 — durable per-owner halt marker (D2).
// ---------------------------------------------------------------------------

void _t303Slice2Body() {
  late AppDatabase db;
  late List<http.BaseRequest> postCalls;
  late String? tokenValue;
  late Future<http.Response> Function(http.BaseRequest) posterFn;
  late SyncQueueProcessor processor;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    postCalls = [];
    tokenValue = 'tok';
    posterFn = (_) async => http.Response('unauthorized', 401);
    processor = backendProcessor(
      db,
      posterFn: (req) => posterFn(req),
      tokenValue: tokenValue,
      postCalls: postCalls,
    );
  });

  tearDown(() => db.close());

  Future<void> seedA() =>
      FillUpRepository(db).create(
        fillUp: FillUp(
          id: const Uuid().v4(),
          timestamp: DateTime(2026, 9, 9, 10),
          litres: 12.0,
          odometerKm: 6000,
          isFullTank: true,
        ),
        bikeId: 'bike-1',
        ownerUid: 'uid-A',
      );

  Future<void> seedB() =>
      FillUpRepository(db).create(
        fillUp: FillUp(
          id: const Uuid().v4(),
          timestamp: DateTime(2026, 9, 9, 11),
          litres: 8.0,
          odometerKm: 6100,
          isFullTank: true,
        ),
        bikeId: 'bike-2',
        ownerUid: 'uid-B',
      );

  Future<List<AuthHaltMarker>> markers() =>
      db.select(db.authHaltMarkers).get();

  Future<void> armA() async {
    await seedA();
    await processor.processPending('uid-A');
    expect(processor.isAuthHalted('uid-A'), isTrue);
  }

  // Fresh machinery over the SAME database = process restart.
  void restart() {
    processor = backendProcessor(
      db,
      posterFn: (req) => posterFn(req),
      tokenValue: tokenValue,
      postCalls: postCalls,
    );
  }

  test('ARM writes one durable marker with source', () async {
    await armA();

    final marks = await markers();
    expect(marks, hasLength(1));
    expect(marks.single.ownerUid, 'uid-A');
    expect(marks.single.armingSource, AuthRevokeSource.second401.name);
    expect(
      marks.single.haltedAt.isAfter(DateTime(2026, 1, 1)),
      isTrue,
    );
  });

  test('null-session arm records nullSession source', () async {
    await seedA();
    tokenValue = null;
    restart();

    await processor.processPending('uid-A');

    expect(processor.isAuthHalted('uid-A'), isTrue);
    expect(postCalls, isEmpty);
    expect((await markers()).single.armingSource,
        AuthRevokeSource.nullSession.name);
  });

  test('RESTART reconstructs halt with zero backend calls', () async {
    await armA();
    final callsAtArm = postCalls.length;
    restart();

    await processor.processPending('uid-A');

    expect(processor.isAuthHalted('uid-A'), isTrue);
    expect(postCalls.length, callsAtArm);
    final rows = await queueRows(db);
    expect(rows, hasLength(2));
    for (final r in rows) {
      expect(r.syncStatus, 'pending');
      expect(r.retryCount, 0);
    }
  });

  test('OFFLINE RESTART stays halted without touching network', () async {
    await armA();
    posterFn = (_) async => throw StateError('must not be called offline');
    restart();

    await processor.processPending('uid-A');

    expect(processor.isAuthHalted('uid-A'), isTrue);
    expect(await markers(), hasLength(1));
  });

  test('ONLINE RESTART stays halted; network alone clears nothing',
      () async {
    await armA();
    postCalls.clear();
    posterFn = okEcho;
    restart();

    await processor.processPending('uid-A');

    // Reachable server, successful transport available — yet nothing is
    // sent and nothing drains: only the D2 proof clears.
    expect(postCalls, isEmpty);
    expect(processor.isAuthHalted('uid-A'), isTrue);
    expect(await queueRows(db), hasLength(2));
    expect(await markers(), hasLength(1));
  });

  test('OWNER ISOLATION: B drains while A marker persists', () async {
    await seedA();
    await seedB();
    await processor.processPending('uid-A');
    expect(await markers(), hasLength(1));

    posterFn = okEcho;
    await processor.processPending('uid-B');

    final rows = await queueRows(db);
    expect(rows.map((r) => r.ownerUid).toSet(), {'uid-A'});
    expect((await markers()).single.ownerUid, 'uid-A');
    expect(processor.isAuthHalted('uid-A'), isTrue);
    expect(processor.isAuthHalted('uid-B'), isFalse);
  });

  test('FOREIGN CLEAR: B proof cannot clear A marker', () async {
    await armA();

    final cleared = await processor.clearAuthHalt(
      ownerUid: 'uid-A',
      proof: const AuthRecoveryProof(ownerUid: 'uid-B'),
    );

    expect(cleared, isFalse);
    expect(await markers(), hasLength(1));
    expect(processor.isAuthHalted('uid-A'), isTrue);
  });

  test('SAME-UID activity alone never clears the marker', () async {
    await armA();
    postCalls.clear();
    posterFn = okEcho;

    // Mere drain attempts (and, by extension, mere authentication with no
    // proven pass) change nothing.
    await processor.processPending('uid-A');
    await processor.processPending('uid-A');

    expect(postCalls, isEmpty);
    expect(await markers(), hasLength(1));
    expect(processor.isAuthHalted('uid-A'), isTrue);
  });

  test('SUCCESSFUL-DRAIN CLEAR: exact D2 condition clears and resumes',
      () async {
    await armA();
    posterFn = okEcho;

    final cleared = await processor.clearAuthHalt(
      ownerUid: 'uid-A',
      proof: const AuthRecoveryProof(ownerUid: 'uid-A'),
    );

    expect(cleared, isTrue);
    expect(await markers(), isEmpty);
    expect(processor.isAuthHalted('uid-A'), isFalse);

    await processor.processPending('uid-A');
    expect(await queueRows(db), isEmpty);
    expect((await db.select(db.fillUps).get()).single.pendingSync, isFalse);
  });

  test('clear with no marker returns false, touches nothing', () async {
    await seedA();

    final cleared = await processor.clearAuthHalt(
      ownerUid: 'uid-A',
      proof: const AuthRecoveryProof(ownerUid: 'uid-A'),
    );

    expect(cleared, isFalse);
    expect(await queueRows(db), hasLength(2));
  });

  test('FAILED RECOVERY re-arms the single marker row', () async {
    await armA();
    posterFn = okEcho;
    expect(
      await processor.clearAuthHalt(
        ownerUid: 'uid-A',
        proof: const AuthRecoveryProof(ownerUid: 'uid-A'),
      ),
      isTrue,
    );
    posterFn = (_) async => http.Response('unauthorized', 401);

    await processor.processPending('uid-A');

    expect(processor.isAuthHalted('uid-A'), isTrue);
    final marks = await markers();
    expect(marks, hasLength(1));
    expect(marks.single.armingSource, AuthRevokeSource.second401.name);
    final rows = await queueRows(db);
    expect(rows, hasLength(2));
    for (final r in rows) {
      expect(r.syncStatus, 'pending');
    }
  });

  test('IDEMPOTENT ARM: concurrent storm yields one marker, one attempt',
      () async {
    await seedA();

    await Future.wait([
      for (var i = 0; i < 10; i++) processor.processPending('uid-A'),
    ]);

    // Single-flight joined the storm into one pass: one POST + one
    // refresh-retry, one marker row, rows pending.
    expect(postCalls, hasLength(2));
    expect(await markers(), hasLength(1));
    expect(processor.isAuthHalted('uid-A'), isTrue);
  });

  test('NO DATA LOSS: watermarks and conflicts survive the halt', () async {
    await seedA();
    await db
        .into(db.syncWatermarks)
        .insert(
          SyncWatermarksCompanion.insert(
            scope: 'fillUps/uid-A/bike-1',
            ownerUid: 'uid-A',
            bikeId: 'bike-1',
            updatedAt: DateTime(2026, 9, 9, 12),
          ),
        );
    await db
        .into(db.syncConflicts)
        .insert(
          SyncConflictsCompanion.insert(
            entityType: 'fill_up',
            entityId: 'kept',
            loserPayload: '{}',
            loserUpdatedAt: DateTime(2026, 9, 9, 12),
            capturedAt: DateTime(2026, 9, 9, 12),
            reason: 'remote-newer',
          ),
        );

    await processor.processPending('uid-A');

    expect(processor.isAuthHalted('uid-A'), isTrue);
    expect(await db.select(db.fillUps).get(), hasLength(1));
    expect(await db.select(db.riderMetrics).get(), hasLength(1));
    expect(await queueRows(db), hasLength(2));
    final mark = (await db.select(db.syncWatermarks).get()).single;
    expect(mark.scope, 'fillUps/uid-A/bike-1');
    expect(mark.lastTsMillis, isNull);
    expect((await db.select(db.syncConflicts).get()).single.entityId,
        'kept');
  });

  test('sign-out wipe clears markers with all rider data', () async {
    // The canonical wipe list must include the marker table: a clean
    // sign-out implies no dirty rows hence no live halt, so a stale
    // marker must never block a future drain for the same UID.
    await armA();

    await db.runRiderWrite(db.clearRiderData);

    expect(await markers(), isEmpty);
    expect(await queueRows(db), isEmpty);
    expect(await db.select(db.fillUps).get(), isEmpty);
  });
}
