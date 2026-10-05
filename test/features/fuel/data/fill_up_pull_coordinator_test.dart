// FillUpPullCoordinator tests (T-301 Slice 3).
//
// In-memory Drift database + scripted fake pull source (no Firestore, no
// network). The fake reproduces production query semantics (plain
// (updatedAt-null-first, docId) ordering with startAfter cursors) so cursor
// progression is genuinely exercised; production Firestore behavior of the
// query shape is documented in fill_up_pull_source.dart.

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/fuel/data/fill_up_pull_coordinator.dart';
import 'package:mainstnd/features/fuel/data/fill_up_pull_source.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';

Map<String, dynamic> _doc({
  required double litres,
  DateTime? updatedAt,
  int odometerKm = 5000,
}) => {
  'timestamp': DateTime(2026, 9, 1, 10),
  'litres': litres,
  'odometerKm': odometerKm,
  'isFullTank': true,
  if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt),
};

/// Fake source reproducing production query semantics per bike:
/// - legacy sweep: null-timestamp docs only, id-ordered, resumed by id;
/// - stamped sweep: full (updatedAt-null-first, docId) ordering, resumed
///   past a (timestamp, id) cursor.
class _FakeSource {
  _FakeSource(this.docsByBike);

  final Map<String, List<RemoteFillUpDoc>> docsByBike;
  final List<Map<String, Object?>> calls = [];
  Future<List<RemoteFillUpDoc>> Function()? onCall;

  Future<List<RemoteFillUpDoc>> call({
    required String uid,
    required String bikeId,
    required int limit,
    PullCursor? after,
    bool legacyOnly = false,
    String? legacyAfterId,
  }) async {
    calls.add({
      'bikeId': bikeId,
      'limit': limit,
      'legacyOnly': legacyOnly,
      'afterTs': after?.timestamp.millisecondsSinceEpoch,
      'afterId': after?.docId ?? legacyAfterId,
    });
    if (onCall != null) await onCall!();
    // Legacy sweep: id-ordered, UNFILTERED (production measured that
    // ordered queries omit field-missing docs and isNull matches only
    // explicit nulls, so the sweep pages by id and the coordinator keeps
    // only missing-timestamp docs).
    if (legacyOnly) {
      List<RemoteFillUpDoc> legacy = [...(docsByBike[bikeId] ?? [])];
      legacy.sort((a, b) => a.id.compareTo(b.id));
      if (legacyAfterId != null) {
        legacy =
            legacy.where((d) => d.id.compareTo(legacyAfterId) > 0).toList();
      }
      return legacy.take(limit).toList();
    }
    // Stamped sweep: (updatedAt-null-first, docId) ordering with cursor.
    List<RemoteFillUpDoc> docs = [...(docsByBike[bikeId] ?? [])];
    docs.sort((a, b) {
      final c = ts(a).compareTo(ts(b));
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    if (after != null) {
      final afterTs = after.timestamp.millisecondsSinceEpoch;
      final afterId = after.docId;
      docs = docs
          .where(
            (d) =>
                ts(d) > afterTs ||
                (ts(d) == afterTs && d.id.compareTo(afterId) > 0),
          )
          .toList();
    }
    return docs.take(limit).toList();
  }

  /// Null timestamps sort before every real timestamp, mirroring
  /// Firestore; stamped docs carry their millis.
  int ts(RemoteFillUpDoc d) {
    final raw = d.data['updatedAt'];
    if (raw is Timestamp) return raw.millisecondsSinceEpoch;
    return -1;
  }
}

void main() {
  late AppDatabase db;
  late _FakeSource source;
  late String? currentUid;
  late FillUpPullCoordinator coordinator;

  FillUpPullCoordinator makeCoordinator({int pageSize = 100}) {
    return FillUpPullCoordinator(
      db: db,
      pullPage: source.call,
      listBikeIds: (_) async => ['bike-1'],
      currentUid: () => currentUid,
      pageSize: pageSize,
    );
  }

  Future<void> seedLocal({
    required String id,
    double litres = 10.0,
    bool pendingSync = false,
    DateTime? authoritativeUpdatedAt,
    bool withQueue = false,
    bool isFullTank = true,
  }) async {
    await db
        .into(db.fillUps)
        .insert(
          FillUpsCompanion.insert(
            id: id,
            timestamp: DateTime(2026, 9, 1, 10),
            litres: litres,
            odometerKm: 5000,
            isFullTank: Value(isFullTank),
            updatedAt: DateTime(2026, 9, 1, 10),
            pendingSync: Value(pendingSync),
            authoritativeUpdatedAt: Value(authoritativeUpdatedAt),
          ),
        );
    if (withQueue) {
      await db
          .into(db.syncQueueEntries)
          .insert(
            SyncQueueEntriesCompanion.insert(
              ownerUid: 'uid-1',
              entityType: 'fill_up',
              entityId: id,
              parentPath: 'users/uid-1/bikes/bike-1',
              operation: 'create',
              syncStatus: 'pending',
              createdAt: DateTime(2026, 9, 1, 10),
            ),
          );
    }
  }

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    source = _FakeSource({});
    currentUid = 'uid-1';
    coordinator = makeCoordinator();
  });

  tearDown(() => db.close());

  final t1 = DateTime.utc(2026, 9, 10, 10);
  final t2 = DateTime.utc(2026, 9, 11, 10);

  group('watermark', () {
    test('no watermark means full pull; cursor persisted per scope', () async {
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'a',
          data: _doc(litres: 1, updatedAt: t1),
        ),
        RemoteFillUpDoc(
          id: 'b',
          data: _doc(litres: 2, updatedAt: t2),
        ),
      ];
      await coordinator.pullForUid('uid-1');

      expect(await db.select(db.fillUps).get(), hasLength(2));
      final wm = await (db.select(
        db.syncWatermarks,
      )..where((t) => t.scope.equals('fillUps/uid-1/bike-1'))).getSingle();
      expect(wm.ownerUid, 'uid-1');
      expect(wm.bikeId, 'bike-1');
      expect(wm.legacyDone, isTrue);
      expect(
        DateTime.fromMillisecondsSinceEpoch(wm.lastTsMillis!, isUtc: true),
        t2,
      );
      expect(wm.lastDocId, 'b');
    });

    test('second run resumes from cursor without duplicating', () async {
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'a',
          data: _doc(litres: 1, updatedAt: t1),
        ),
      ];
      await coordinator.pullForUid('uid-1');
      final callsAfterFirst = source.calls.length;

      await coordinator.pullForUid('uid-1');
      // Head-check + empty stamped page: no new rows, no dupes.
      expect(await db.select(db.fillUps).get(), hasLength(1));
      expect(source.calls.length, greaterThan(callsAfterFirst));
      // A later call carried the committed cursor forward.
      final resumed = source.calls.skip(callsAfterFirst).toList();
      expect(resumed, isNotEmpty);
      expect(resumed.last['afterId'], 'a');
      // Cursor docIds are always real non-empty ids: the native SDK
      // rejects bare strings (and empty ids are not valid path segments)
      // in __name__ bounds.
      for (final call in source.calls) {
        final id = call['afterId'] as String?;
        expect(id == null || id.isNotEmpty, isTrue);
      }
    });

    test('empty initial pull completes without inventing a cursor', () async {
      await coordinator.pullForUid('uid-1');
      final wm = await (db.select(
        db.syncWatermarks,
      )..where((t) => t.scope.equals('fillUps/uid-1/bike-1'))).getSingle();
      expect(wm.legacyDone, isTrue);
      expect(wm.lastTsMillis, isNull);
      expect(wm.lastDocId, isNull);
      expect(await db.select(db.fillUps).get(), isEmpty);
    });

    test(
      'legacy straggler after cursor advance is picked up next run',
      () async {
        // Cutover-skew regression: a null-timestamp doc landing after the
        // stamped cursor moved past must still be found — by the per-run
        // head-check, with no isNull filter and no null cursor anywhere.
        source.docsByBike['bike-1'] = [
          RemoteFillUpDoc(
            id: 's',
            data: _doc(litres: 1, updatedAt: t1),
          ),
        ];
        await coordinator.pullForUid('uid-1');
        expect(await db.select(db.fillUps).get(), hasLength(1));

        // Straggler lands late (old app version, direct write, no updatedAt).
        source.docsByBike['bike-1'] = [
          RemoteFillUpDoc(
            id: 's',
            data: _doc(litres: 1, updatedAt: t1),
          ),
          RemoteFillUpDoc(id: 'legacy-late', data: _doc(litres: 7)),
        ];
        await coordinator.pullForUid('uid-1');

        final rows = await db.select(db.fillUps).get();
        expect(rows.map((r) => r.id).toSet(), {'s', 'legacy-late'});
        final late = rows.firstWhere((r) => r.id == 'legacy-late');
        expect(late.litres, 7.0);
        expect(late.authoritativeUpdatedAt, isNull);
        // Stamped cursor survived the legacy commit untouched.
        final wm = await (db.select(
          db.syncWatermarks,
        )..where((t) => t.scope.equals('fillUps/uid-1/bike-1'))).getSingle();
        expect(
          DateTime.fromMillisecondsSinceEpoch(wm.lastTsMillis!, isUtc: true),
          t1,
        );
        expect(wm.lastDocId, 's');
      },
    );

    test('pages progress with bounded size', () async {
      coordinator = makeCoordinator(pageSize: 2);
      source.docsByBike['bike-1'] = [
        for (var i = 0; i < 5; i++)
          RemoteFillUpDoc(
            id: 'd$i',
            data: _doc(litres: i.toDouble(), updatedAt: t1),
          ),
      ];
      await coordinator.pullForUid('uid-1');
      expect(await db.select(db.fillUps).get(), hasLength(5));
      final limits = source.calls.map((c) => c['limit']).toSet();
      expect(limits, {2});
    });

    test('stamped docs sharing a legacy sweep page are not lost', () async {
      // The legacy sweep pages by id across ALL docs; stamped docs met
      // there are skipped by the sweep and flow through the stamped
      // sweep, which advances the watermark past them.
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(id: 'legacy-x', data: _doc(litres: 7)),
        RemoteFillUpDoc(id: 's1', data: _doc(litres: 1, updatedAt: t1)),
        RemoteFillUpDoc(id: 's2', data: _doc(litres: 2, updatedAt: t2)),
      ];
      await coordinator.pullForUid('uid-1');

      final rows = await db.select(db.fillUps).get();
      expect(rows.map((r) => r.id).toSet(), {'legacy-x', 's1', 's2'});
      final wm = await (db.select(
        db.syncWatermarks,
      )..where((t) => t.scope.equals('fillUps/uid-1/bike-1'))).getSingle();
      expect(
        DateTime.fromMillisecondsSinceEpoch(wm.lastTsMillis!, isUtc: true),
        t2,
      );
      expect(wm.lastDocId, 's2');
    });
  });

  group('commit ordering', () {
    test('failed page leaves watermark; resume completes', () async {
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'a',
          data: _doc(litres: 1, updatedAt: t1),
        ),
        // Malformed but STAMPED (bad litres type): aborts page 2 after
        // page 1 commits, exercising resume instead of the legacy path.
        RemoteFillUpDoc(
          id: 'b',
          data: {
            ..._doc(litres: 2, updatedAt: t1),
            'litres': 'lots',
          },
        ),
        RemoteFillUpDoc(
          id: 'c',
          data: _doc(litres: 3, updatedAt: t2),
        ),
      ];
      coordinator = makeCoordinator(pageSize: 1);
      // The malformed page aborts the run LOUDLY (not silently): the
      // caller contains the error, the committed page stays committed.
      await expectLater(
        coordinator.pullForUid('uid-1'),
        throwsA(isA<StateError>()),
      );
      // Page 1 committed; page 2 (malformed 'b') aborted the run.
      expect((await db.select(db.fillUps).get()).map((r) => r.id), ['a']);
      var wm = await (db.select(
        db.syncWatermarks,
      )..where((t) => t.scope.equals('fillUps/uid-1/bike-1'))).getSingle();
      expect(wm.lastDocId, 'a');

      // Fix the source and resume: picks up after 'a', completes.
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'a',
          data: _doc(litres: 1, updatedAt: t1),
        ),
        RemoteFillUpDoc(
          id: 'b',
          data: _doc(litres: 2, updatedAt: t1),
        ),
        RemoteFillUpDoc(
          id: 'c',
          data: _doc(litres: 3, updatedAt: t2),
        ),
      ];
      await coordinator.pullForUid('uid-1');
      expect(await db.select(db.fillUps).get(), hasLength(3));
      wm = await (db.select(
        db.syncWatermarks,
      )..where((t) => t.scope.equals('fillUps/uid-1/bike-1'))).getSingle();
      expect(wm.lastDocId, 'c');
    });
  });

  group('absence', () {
    test('remote absence never deletes local rows', () async {
      await seedLocal(id: 'local-only', pendingSync: true, withQueue: true);
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'remote',
          data: _doc(litres: 9, updatedAt: t1),
        ),
      ];
      await coordinator.pullForUid('uid-1');

      final rows = await db.select(db.fillUps).get();
      expect(rows.map((r) => r.id).toSet(), {'local-only', 'remote'});
      expect(rows.firstWhere((r) => r.id == 'local-only').litres, 10.0);
    });
  });

  group('LWW', () {
    test('remote newer replaces local canonical state', () async {
      await seedLocal(id: 'x', litres: 10.0, authoritativeUpdatedAt: t1);
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'x',
          data: _doc(litres: 20.0, updatedAt: t2),
        ),
      ];
      await coordinator.pullForUid('uid-1');

      final row = await (db.select(
        db.fillUps,
      )..where((t) => t.id.equals('x'))).getSingle();
      expect(row.litres, 20.0);
      expect(row.authoritativeUpdatedAt?.toUtc(), t2);
      // Clean convergence: nothing to preserve.
      expect(await db.select(db.syncConflicts).get(), isEmpty);
    });

    test('local newer remains canonical', () async {
      await seedLocal(
        id: 'x',
        litres: 10.0,
        authoritativeUpdatedAt: t2,
        pendingSync: true,
        withQueue: true,
      );
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'x',
          data: _doc(litres: 20.0, updatedAt: t1),
        ),
      ];
      await coordinator.pullForUid('uid-1');

      final row = await (db.select(
        db.fillUps,
      )..where((t) => t.id.equals('x'))).getSingle();
      expect(row.litres, 10.0);
      expect(await db.select(db.syncConflicts).get(), isEmpty);
      // Still pending: the local edit will push in due course.
      expect(row.pendingSync, isTrue);
      expect(await db.select(db.syncQueueEntries).get(), hasLength(1));
    });

    test(
      'null remote timestamp loses to stamped local (epoch policy)',
      () async {
        await seedLocal(id: 'x', litres: 10.0, authoritativeUpdatedAt: t1);
        source.docsByBike['bike-1'] = [
          RemoteFillUpDoc(id: 'x', data: _doc(litres: 20.0)),
        ];
        await coordinator.pullForUid('uid-1');

        final row = await (db.select(
          db.fillUps,
        )..where((t) => t.id.equals('x'))).getSingle();
        expect(row.litres, 10.0);
        expect(await db.select(db.syncConflicts).get(), isEmpty);
      },
    );

    test(
      'null local timestamp loses to stamped remote (epoch policy)',
      () async {
        await seedLocal(id: 'x', litres: 10.0);
        source.docsByBike['bike-1'] = [
          RemoteFillUpDoc(
            id: 'x',
            data: _doc(litres: 20.0, updatedAt: t2),
          ),
        ];
        await coordinator.pullForUid('uid-1');

        final row = await (db.select(
          db.fillUps,
        )..where((t) => t.id.equals('x'))).getSingle();
        expect(row.litres, 20.0);
        expect(await db.select(db.syncConflicts).get(), isEmpty);
      },
    );

    test('equal timestamps resolve deterministically by content', () async {
      await seedLocal(id: 'x', litres: 10.0, authoritativeUpdatedAt: t1);
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'x',
          data: _doc(litres: 20.0, updatedAt: t1),
        ),
      ];
      await coordinator.pullForUid('uid-1');

      // Both sides would compute this same winner from the same pair:
      // canonical CONTENT forms (identity/attribution excluded) with date
      // fields normalized to UTC (zone must not decide ties),
      // lexicographically-greater wins.
      Map<String, dynamic> tieForm(Map<String, dynamic> form) {
        final out = Map<String, dynamic>.from(form);
        for (final key in ['timestamp', 'authoritativeUpdatedAt']) {
          final value = out[key];
          if (value is String) {
            out[key] = DateTime.parse(value).toUtc().toIso8601String();
          }
        }
        out.remove('id');
        out.remove('bikeId');
        return out;
      }

      FillUp base(double litres) => FillUp(
        id: 'x',
        bikeId: 'bike-1',
        timestamp: DateTime(2026, 9, 1, 10),
        litres: litres,
        odometerKm: 5000,
        isFullTank: true,
        authoritativeUpdatedAt: t1,
      );
      final remoteWins =
          jsonEncode(
            tieForm(base(20.0).toMap()),
          ).compareTo(jsonEncode(tieForm(base(10.0).toMap()))) >
          0;

      final row = await (db.select(
        db.fillUps,
      )..where((t) => t.id.equals('x'))).getSingle();
      expect(row.litres, remoteWins ? 20.0 : 10.0);
    });
  });

  group('pending local conflict', () {
    test(
      'pending local + remote newer preserves loser, adopts remote',
      () async {
        await seedLocal(
          id: 'x',
          litres: 10.0,
          pendingSync: true,
          withQueue: true,
        );
        source.docsByBike['bike-1'] = [
          RemoteFillUpDoc(
            id: 'x',
            data: _doc(litres: 20.0, updatedAt: t2),
          ),
        ];
        await coordinator.pullForUid('uid-1');

        // Canonical is now the remote version, no longer pending.
        final row = await (db.select(
          db.fillUps,
        )..where((t) => t.id.equals('x'))).getSingle();
        expect(row.litres, 20.0);
        expect(row.pendingSync, isFalse);
        expect(row.authoritativeUpdatedAt?.toUtc(), t2);

        // The losing local edit is preserved visibly with its content.
        final conflicts = await db.select(db.syncConflicts).get();
        expect(conflicts, hasLength(1));
        final conflict = conflicts.single;
        expect(conflict.entityType, 'fill_up');
        expect(conflict.entityId, 'x');
        expect(conflict.reason, 'remote-newer');
        expect(conflict.resolved, isFalse);
        final loser = jsonDecode(conflict.loserPayload) as Map<String, dynamic>;
        expect(loser['litres'], 10.0);
        expect(DateTime.parse(conflict.winnerUpdatedAt.toString()).toUtc(), t2);

        // The stale pending queue row is gone: the drain cannot resurrect
        // the losing content on the next pass.
        expect(await db.select(db.syncQueueEntries).get(), isEmpty);
      },
    );

    test('repeated pull does not duplicate the visible loser', () async {
      await seedLocal(
        id: 'x',
        litres: 10.0,
        pendingSync: true,
        withQueue: true,
      );
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'x',
          data: _doc(litres: 20.0, updatedAt: t2),
        ),
      ];
      await coordinator.pullForUid('uid-1');
      await coordinator.pullForUid('uid-1');
      expect(await db.select(db.syncConflicts).get(), hasLength(1));
    });
  });

  group('clean hydration', () {
    test('no pending local edit means no conflict record', () async {
      await seedLocal(id: 'x', litres: 10.0, authoritativeUpdatedAt: t1);
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'x',
          data: _doc(litres: 20.0, updatedAt: t2),
        ),
      ];
      await coordinator.pullForUid('uid-1');
      expect(await db.select(db.syncConflicts).get(), isEmpty);
      // But the dirty check still sees a clean device.
      final dirty = await db.dirtyRiderData('uid-1');
      expect(dirty.isDirty, isFalse);
    });
  });

  group('auth/session', () {
    test('signed-out pull does nothing', () async {
      currentUid = null;
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'a',
          data: _doc(litres: 1, updatedAt: t1),
        ),
      ];
      await coordinator.pullForUid('uid-1');
      expect(source.calls, isEmpty);
      expect(await db.select(db.fillUps).get(), isEmpty);
    });

    test('UID change mid-run aborts without cross-UID commits', () async {
      var calls = 0;
      final multi = FillUpPullCoordinator(
        db: db,
        pullPage: source.call,
        listBikeIds: (_) async => ['bike-1', 'bike-2'],
        currentUid: () {
          calls++;
          // Flip identity after the first bike's queries start.
          return calls <= 3 ? 'uid-1' : 'uid-other';
        },
      );
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'a',
          data: _doc(litres: 1, updatedAt: t1),
        ),
      ];
      source.docsByBike['bike-2'] = [
        RemoteFillUpDoc(
          id: 'b',
          data: _doc(litres: 2, updatedAt: t1),
        ),
      ];
      await multi.pullForUid('uid-1');

      // Bike-2 was never touched: no rows, no watermark under any scope.
      final rows = await db.select(db.fillUps).get();
      expect(rows.any((r) => r.id == 'b'), isFalse);
      final marks = await db.select(db.syncWatermarks).get();
      expect(marks.any((m) => m.bikeId == 'bike-2'), isFalse);
    });
  });

  group('single-flight', () {
    test('overlapping pulls run once', () async {
      var queries = 0;
      final gated = FillUpPullCoordinator(
        db: db,
        pullPage:
            ({
              required String uid,
              required String bikeId,
              required int limit,
              PullCursor? after,
              bool legacyOnly = false,
              String? legacyAfterId,
            }) async {
              queries++;
              await Future<void>.delayed(const Duration(milliseconds: 50));
              return const [];
            },
        listBikeIds: (_) async => ['bike-1'],
        currentUid: () => 'uid-1',
      );
      final f1 = gated.pullForUid('uid-1');
      final f2 = gated.pullForUid('uid-1');
      expect(identical(f1, f2), isTrue);
      await Future.wait([f1, f2]);
      // One execution: head query (empty) + stamped query (empty).
      expect(queries, 2);
    });
  });

  group('metrics + dirty', () {
    test('pull recomputes the counter monotonically and enqueues', () async {
      await db
          .into(db.riderMetrics)
          .insert(
            RiderMetricsCompanion.insert(
              ownerUid: 'uid-1',
              fillUpsLogged: const Value(0),
              updatedAt: DateTime(2026, 9, 1),
            ),
          );
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'a',
          data: _doc(litres: 1, updatedAt: t1),
        ),
        RemoteFillUpDoc(
          id: 'b',
          data: _doc(litres: 2, updatedAt: t2),
        ),
      ];
      await coordinator.pullForUid('uid-1');

      final metrics = (await db.select(db.riderMetrics).get()).single;
      expect(metrics.fillUpsLogged, 2);
      final queued = await db.select(db.syncQueueEntries).get();
      expect(
        queued.where((e) => e.entityType == 'rider_metrics'),
        hasLength(1),
      );
    });

    test('another owner metrics row does not break the recompute', () async {
      await db.into(db.riderMetrics).insert(
            RiderMetricsCompanion.insert(
              ownerUid: 'uid-1',
              fillUpsLogged: const Value(0),
              updatedAt: DateTime(2026, 9, 1),
            ),
          );
      // A second signed-in-on-this-device owner (stale local rows): the
      // recompute must scope to the pulling owner, never throw
      // "Too many elements", and never touch the other row.
      await db.into(db.riderMetrics).insert(
            RiderMetricsCompanion.insert(
              ownerUid: 'uid-2',
              fillUpsLogged: const Value(99),
              updatedAt: DateTime(2026, 9, 1),
            ),
          );
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'a',
          data: _doc(litres: 1, updatedAt: t1),
        ),
        RemoteFillUpDoc(
          id: 'b',
          data: _doc(litres: 2, updatedAt: t2),
        ),
      ];
      await coordinator.pullForUid('uid-1');

      final rows = await db.select(db.riderMetrics).get();
      final mine = rows.singleWhere((r) => r.ownerUid == 'uid-1');
      final theirs = rows.singleWhere((r) => r.ownerUid == 'uid-2');
      expect(mine.fillUpsLogged, 2);
      expect(theirs.fillUpsLogged, 99);
    });

    test('unresolved conflicts block sign-out like other dirty data', () async {
      await seedLocal(
        id: 'x',
        litres: 10.0,
        pendingSync: true,
        withQueue: true,
      );
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'x',
          data: _doc(litres: 20.0, updatedAt: t2),
        ),
      ];
      await coordinator.pullForUid('uid-1');

      final dirty = await db.dirtyRiderData('uid-1');
      expect(dirty.unresolvedConflicts, 1);
      expect(dirty.isDirty, isTrue);
    });
  });

  group('legacy offset-shift repair (5 Oct -> 6 Oct regression)', () {
    const ist = Duration(hours: 5, minutes: 30);
    // Correct device event: 5 Oct 15:05:12 UTC (= 20:35:12 IST); the old
    // offset-less serialization stored its wall clock as 20:35:12 UTC.
    final event = DateTime.utc(2026, 10, 5, 15, 5, 12);
    final shifted = DateTime.utc(2026, 10, 5, 20, 35, 12);

    FillUpPullCoordinator istCoordinator() => FillUpPullCoordinator(
          db: db,
          pullPage: source.call,
          listBikeIds: (_) async => ['bike-1'],
          currentUid: () => currentUid,
          zoneOffsetOverride: (_) => ist,
        );

    Future<void> seedRow({
      required String id,
      required DateTime timestamp,
      required DateTime updatedAt,
      DateTime? authoritativeUpdatedAt,
      double litres = 5.0,
    }) =>
        db.into(db.fillUps).insert(
              FillUpsCompanion.insert(
                id: id,
                bikeId: const Value('bike-1'),
                timestamp: timestamp,
                litres: litres,
                odometerKm: 900,
                updatedAt: updatedAt,
                pendingSync: const Value(false),
                authoritativeUpdatedAt: Value(authoritativeUpdatedAt),
              ),
            );

    Future<FillUpRow> fillRow(String id) => (db.select(db.fillUps)
          ..where((t) => t.id.equals(id)))
        .getSingle();

    Map<String, dynamic> shiftedDoc({
      required double litres,
      required DateTime event,
      required DateTime serverStamp,
    }) =>
        {
          'timestamp': event,
          'litres': litres,
          'odometerKm': 900,
          'isFullTank': true,
          'updatedAt': Timestamp.fromDate(serverStamp),
        };

    test('a shifted remote event is normalized before merge, not stored',
        () async {
      // Local row is correct; the remote copy still carries the legacy
      // shift with a NEWER server stamp, so without normalization the
      // merge would overwrite the good local instant (the pull-back
      // answer that corrupted the 900 km record).
      await seedRow(
        id: 'x',
        timestamp: event,
        updatedAt: event,
        authoritativeUpdatedAt: event.subtract(const Duration(hours: 1)),
      );
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'x',
          data: shiftedDoc(
            litres: 5.0,
            event: shifted,
            serverStamp: event.add(const Duration(seconds: 10)),
          ),
        ),
      ];

      await istCoordinator().pullForUid('uid-1');

      // Still the true instant — would be `shifted` without the guard.
      expect((await fillRow('x')).timestamp.millisecondsSinceEpoch,
          event.millisecondsSinceEpoch);
    });

    test('a valid newer remote still merges (no over-normalization)',
        () async {
      await seedRow(
        id: 'y',
        timestamp: event,
        updatedAt: event,
        authoritativeUpdatedAt: event.subtract(const Duration(hours: 1)),
      );
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'y',
          data: shiftedDoc(
            litres: 7.0,
            event: event,
            serverStamp: event.add(const Duration(seconds: 10)),
          ),
        ),
      ];

      await istCoordinator().pullForUid('uid-1');

      final row = await fillRow('y');
      expect(row.timestamp.millisecondsSinceEpoch,
          event.millisecondsSinceEpoch);
      expect(row.litres, 7.0);
    });

    test('fresh inserts without a local row are preserved untouched',
        () async {
      source.docsByBike['bike-1'] = [
        RemoteFillUpDoc(
          id: 'z',
          data: shiftedDoc(
            litres: 5.0,
            event: shifted,
            serverStamp: event.add(const Duration(seconds: 10)),
          ),
        ),
      ];

      await istCoordinator().pullForUid('uid-1');

      // No local commit-time evidence exists, so the doc is stored as-is.
      expect((await fillRow('z')).timestamp.millisecondsSinceEpoch,
          shifted.millisecondsSinceEpoch);
    });
  });
}
