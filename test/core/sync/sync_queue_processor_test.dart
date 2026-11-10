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
    'legacy success clears the flag and removes the queue row together',
    () async {
      // Device-observed divergence guard: a cleared flag beside a surviving
      // queue entry must never result from one success, so both effects are
      // asserted in the same test (the implementation commits them in one
      // transaction).
      await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
      await processor.processPending('uid-1');

      final fillUps = await db.select(db.fillUps).get();
      expect(fillUps.single.pendingSync, isFalse);
      expect(await db.select(db.syncQueueEntries).get(), isEmpty);
    },
  );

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
        // Future direct-write entities (Bike/profile shapes): payload
        // reconstruction already returns null for unknown types, so
        // the rows are skipped before any transport decision. Belt and
        // braces with isBackendRouted: unknown types can never enter the
        // backend.
        for (final type in ['bike', 'ride']) {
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

    test(
      'HTTP 503 stays retryable with backoff and never clears the flag',
      () async {
        // Device-observed shape (vivo retry-10 row): the worker answers
        // 503, the entry must stay pending with a bumped retry count, the
        // entity flag must stay set, and no authoritative timestamp may be
        // stored — a later eligible pass, not this one, decides.
        await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
        final p = SyncQueueProcessor(
          db,
          stubWriter(),
          backendWriter: backend((_) async => http.Response('', 503)),
        );
        await p.processPending('uid-1');

        final entries = await db.select(db.syncQueueEntries).get();
        final fillEntry = entries.firstWhere((e) => e.entityType == 'fill_up');
        expect(fillEntry.syncStatus, 'pending');
        expect(fillEntry.retryCount, 1);
        expect(fillEntry.lastAttemptedAt, isNotNull);
        final row = (await db.select(db.fillUps).get()).single;
        expect(row.pendingSync, isTrue);
        expect(row.authoritativeUpdatedAt, isNull);
      },
    );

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

  group('permanent-sync fix — connectivity and acknowledgement', () {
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

    http.Response successFor(Map body) => http.Response(
      jsonEncode({
        'success': true,
        'entity': {},
        'updatedAt': '2026-09-17T04:04:17Z',
        'idempotencyKey': (body)['idempotencyKey'],
      }),
      200,
    );

    test('new online operation drains promptly without waiting', () async {
      // A freshly enqueued entry (never attempted, no backoff) is picked
      // up by the very next pass — no poll interval, no backoff involved.
      await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
      var backendCalls = 0;
      final p = SyncQueueProcessor(
        db,
        stubWriter(),
        backendWriter: backend((req) async {
          backendCalls++;
          return successFor(jsonDecode((req as http.Request).body) as Map);
        }),
      );
      await p.processPending('uid-1');
      expect(backendCalls, 2);
      expect(await db.select(db.syncQueueEntries).get(), isEmpty);
    });

    test('offline failure retains the operation and stays retryable', () async {
      await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
      final p = SyncQueueProcessor(
        db,
        stubWriter(),
        backendWriter: backend(
          (_) async => throw const SocketExceptionOffline(),
        ),
      );
      await p.processPending('uid-1');

      final entries = await db.select(db.syncQueueEntries).get();
      expect(entries, hasLength(2));
      for (final e in entries) {
        expect(e.syncStatus, 'pending');
        expect(e.retryCount, 1);
        expect(e.lastAttemptedAt, isNotNull);
        expect(e.failureCode, isNull);
      }
      // The entity still needs sync; nothing was acknowledged.
      expect((await db.select(db.fillUps).get()).single.pendingSync, isTrue);
    });

    test(
      'backoff still gates normal drains after a transient failure',
      () async {
        await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
        var calls = 0;
        final p = SyncQueueProcessor(
          db,
          stubWriter(),
          backendWriter: backend((req) async {
            calls++;
            if (calls == 1) throw const SocketExceptionOffline();
            return successFor(jsonDecode((req as http.Request).body) as Map);
          }),
        );
        await p.processPending('uid-1');
        expect(calls, 2); // fill_up + metrics attempted once each
        // Immediate normal re-drain stays inside the backoff window.
        await p.processPending('uid-1');
        expect(calls, 2, reason: 'backoff skips without bypass');
      },
    );

    test(
      'connectivity-restoration drain bypasses the backoff window',
      () async {
        await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
        var online = false;
        var calls = 0;
        final p = SyncQueueProcessor(
          db,
          stubWriter(),
          backendWriter: backend((req) async {
            calls++;
            if (!online) throw const SocketExceptionOffline();
            return successFor(jsonDecode((req as http.Request).body) as Map);
          }),
        );
        await p.processPending('uid-1');
        expect(calls, 2, reason: 'both entries attempted once while offline');
        expect(await db.select(db.syncQueueEntries).get(), hasLength(2));

        // Connectivity returns: the restoration drain (bypassBackoff, as
        // wired to notifyConnectivityRestored/resume/initial) re-probes
        // immediately instead of waiting out the 30 s window.
        online = true;
        await p.processPending('uid-1', bypassBackoff: true);
        expect(calls, 4, reason: 'restoration re-probes without waiting');
        expect(await db.select(db.syncQueueEntries).get(), isEmpty);
        expect(
          (await db.select(db.fillUps).get()).single.authoritativeUpdatedAt
              ?.toUtc(),
          stamped,
        );
      },
    );

    test(
      'verified replay acknowledges atomically (flag + queue together)',
      () async {
        await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
        final p = SyncQueueProcessor(
          db,
          stubWriter(),
          backendWriter: backend((req) async {
            final body = jsonDecode((req as http.Request).body) as Map;
            return http.Response(
              jsonEncode({
                'success': true,
                'duplicate': true,
                'entity': {},
                'updatedAt': '2026-09-17T04:04:17Z',
                'idempotencyKey': body['idempotencyKey'],
                'entityType': body['entityType'],
                'entityId': body['entityId'],
                'operation': body['operation'],
              }),
              200,
            );
          }),
        );
        await p.processPending('uid-1');

        final row = (await db.select(db.fillUps).get()).single;
        expect(row.pendingSync, isFalse);
        expect(row.authoritativeUpdatedAt?.toUtc(), stamped);
        expect(await db.select(db.syncQueueEntries).get(), isEmpty);
      },
    );

    test(
      'conflict (409) never clears pending state or the queue entry',
      () async {
        await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
        final p = SyncQueueProcessor(
          db,
          stubWriter(),
          backendWriter: backend(
            (_) async => http.Response(
              jsonEncode({
                'success': false,
                'error': {'code': 'CONFLICT'},
              }),
              409,
            ),
          ),
        );
        await p.processPending('uid-1');

        // Terminal classification, but the entity flag is untouched and the
        // queue row survives as terminally failed (never deleted, never
        // silently acknowledged).
        final row = (await db.select(db.fillUps).get()).single;
        expect(row.pendingSync, isTrue);
        expect(row.authoritativeUpdatedAt, isNull);
        final entries = await db.select(db.syncQueueEntries).get();
        expect(entries, hasLength(2));
        for (final e in entries) {
          expect(e.syncStatus, 'failed');
          expect(e.failureCode, SyncFailureCode.invalidArgument);
        }
      },
    );

    test('wrong-operation echo never acknowledges the entry', () async {
      await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
      final p = SyncQueueProcessor(
        db,
        stubWriter(),
        backendWriter: backend((req) async {
          final body = jsonDecode((req as http.Request).body) as Map;
          return http.Response(
            jsonEncode({
              'success': true,
              'entity': {},
              'updatedAt': '2026-09-17T04:04:17Z',
              'idempotencyKey': body['idempotencyKey'],
              'entityType': body['entityType'],
              'entityId': body['entityId'],
              'operation': 'update', // not the queued 'create'
            }),
            200,
          );
        }),
      );
      await p.processPending('uid-1');

      expect((await db.select(db.fillUps).get()).single.pendingSync, isTrue);
      expect(await db.select(db.syncQueueEntries).get(), hasLength(2));
    });

    test(
      'two UIDs drain independently with disjoint idempotency keys',
      () async {
        await seedFillUp(ownerUid: 'uid-1', bikeId: 'b1');
        await seedFillUp(ownerUid: 'uid-2', bikeId: 'b2');
        final seenKeys = <String, String>{};
        final p = SyncQueueProcessor(
          db,
          stubWriter(),
          backendWriter: backend((req) async {
            final body = jsonDecode((req as http.Request).body) as Map;
            // Attribute each request to its owner via the parentPath.
            final parent = body['parentPath'] as String;
            final owner = parent.split('/')[1];
            seenKeys['$owner:${body['entityType']}'] =
                body['idempotencyKey'] as String;
            return successFor(body);
          }),
        );
        await p.processPending('uid-1');
        await p.processPending('uid-2');

        expect(await db.select(db.syncQueueEntries).get(), isEmpty);
        // Same entity types, different owners: keys never match, so no
        // cross-acknowledgement is possible.
        expect(seenKeys['uid-1:fill_up'], isNot(seenKeys['uid-2:fill_up']));
        expect(seenKeys['uid-1:fill_up'], startsWith('uid-1:'));
        expect(seenKeys['uid-2:fill_up'], startsWith('uid-2:'));
      },
    );

    test(
      'reused integer-style keys are impossible: keys embed identity',
      () async {
        await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
        final keys = <String>[];
        final p = SyncQueueProcessor(
          db,
          stubWriter(),
          backendWriter: backend((req) async {
            final body = jsonDecode((req as http.Request).body) as Map;
            keys.add(body['idempotencyKey'] as String);
            return successFor(body);
          }),
        );
        await p.processPending('uid-1');
        expect(keys, hasLength(2));
        for (final k in keys) {
          expect(RegExp(r'^[0-9]+$').hasMatch(k), isFalse);
        }
      },
    );

    test(
      'single-flight still joins concurrent drains (no duplicate writes)',
      () async {
        await seedFillUp(ownerUid: 'uid-1', bikeId: 'bike-1');
        gate = Completer<void>();
        final p = SyncQueueProcessor(
          db,
          stubWriter(),
          backendWriter: backend((req) async {
            if (gate != null) await gate!.future;
            return successFor(jsonDecode((req as http.Request).body) as Map);
          }),
        );
        final f1 = p.processPending('uid-1');
        final f2 = p.processPending('uid-1', bypassBackoff: true);
        expect(identical(f1, f2), isTrue);
        gate!.complete();
        await Future.wait([f1, f2]);
        expect(await db.select(db.syncQueueEntries).get(), isEmpty);
      },
    );
  });
}

class SocketExceptionOffline implements Exception {
  const SocketExceptionOffline();
  @override
  String toString() => 'SocketException: offline (test)';
}
