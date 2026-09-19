// T-302 Slice 3 — restore integration validation (Objectives 1–8).
//
// End-to-end runs through the REAL ReferenceDataHydrator + REAL
// FillUpPullCoordinator + REAL RestoreCoordinator over an in-memory Drift
// database. The only fakes are the two network seams the architecture
// already isolates: the reference fetcher and the FillUpPageQuery source
// (scripted remote). No Firestore, no emulator, no reads of real user data.
//
// Conventions:
// - pageSize 2 forces multi-page pulls so restores are never trivially
//   instantaneous and kill/resume has real mid-run states to land in.
// - "Restart the application" = discard ALL coordinator objects and build
//   fresh ones over the SAME database (all coordinator state is in-memory;
//   all durable state is in the DB — exactly the process-death boundary).
// - "Kill" = a StateError thrown from the page seam mid-run (test
//   infrastructure only; no production sleeps/delays). The in-flight run
//   observes it as a crash: committed pages + watermarks survive, nothing
//   else does.
// - Instrumentation captured per test: UID, bike IDs, expected remote
//   counts, local counts before/after, watermarks before/after, conflict
//   count, full state-transition log, run kind (fresh/resumed/retried).
//   Nothing secret is logged (no tokens, headers, or credentials exist at
//   this layer at all).

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/bikes/bike_repository.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/sync/reference_data_hydrator.dart';
import 'package:mainstnd/features/fuel/data/fill_up_pull_coordinator.dart';
import 'package:mainstnd/features/fuel/data/fill_up_pull_source.dart';
import 'package:mainstnd/features/fuel/data/restore_coordinator.dart';
import 'package:mainstnd/features/fuel/domain/models/restore_state.dart';

const _uid = 'uid-1';

Map<String, dynamic> _vehicle() => <String, dynamic>{
  'id': 'ktm_390_duke_399',
  'brand': 'KTM',
  'model': '390 Duke',
  'variant': 'Standard',
  'category': 'motorcycle',
  'engineDisplacement': 398.63,
  'fuelType': 'petrol',
  'emissionStandard': 'BS6_PHASE_2',
  'buildType': 'CKD',
  'generation': '399cc Generation',
  'productionFrom': 2024,
  'market': 'India',
  'status': 'current',
  'verificationStatus': 'needs_review',
  'source': <String, dynamic>{'sourceType': 'owner_manual'},
  'lastVerified': '2026-08-16',
};

final _base = DateTime.utc(2026, 9, 10, 10);

/// One remote doc. Distinct authoritative timestamps keep cursors
/// deterministic; litres encode origin for readable assertions.
Map<String, dynamic> _fillUp(double litres, int hourOffset) {
  final updatedAt = _base.add(Duration(hours: hourOffset));
  return {
    'timestamp': updatedAt.subtract(const Duration(hours: 1)),
    'litres': litres,
    'odometerKm': 5000 + litres * 10,
    'isFullTank': true,
    'updatedAt': Timestamp.fromDate(updatedAt),
  };
}

Bike _bike(String id) =>
    Bike(bikeId: id, vehicleId: 'ktm_390_duke_399', currentOdometer: 0);

void main() {
  late AppDatabase db;
  late Map<String, List<RemoteFillUpDoc>> remote;
  late List<Bike> snapshot;
  late String? currentUid;
  late bool referenceSucceeds;

  /// Kill seam (test infra only): throw from the Nth stamped page fetch
  /// (1-based, across all bikes in run order). Null disables.
  late int? killOnStampedFetch;
  late int stampedFetches;

  /// UID-safety seam (test infra only): when serving a resumed stamped
  /// page (after != null) for bike-a, flip the session first — models a
  /// sign-in change landing mid-bike.
  late bool flipUidWhenResumingBikeA;

  int remoteTs(RemoteFillUpDoc d) {
    final raw = d.data['updatedAt'];
    if (raw is Timestamp) return raw.millisecondsSinceEpoch;
    return 0;
  }

  Future<List<RemoteFillUpDoc>> fakePages({
    required String uid,
    required String bikeId,
    required int limit,
    PullCursor? after,
    bool legacyOnly = false,
    String? legacyAfterId,
  }) async {
    if (legacyOnly) return const [];
    stampedFetches++;
    if (killOnStampedFetch != null && stampedFetches >= killOnStampedFetch!) {
      throw StateError('simulated process death');
    }
    if (flipUidWhenResumingBikeA && bikeId == 'bike-a' && after != null) {
      currentUid = 'uid-B';
    }
    var docs = <RemoteFillUpDoc>[...(remote[bikeId] ?? [])];
    docs.sort((a, b) {
      final c = remoteTs(a).compareTo(remoteTs(b));
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    if (after != null) {
      docs = docs
          .where(
            (d) =>
                remoteTs(d) > after.timestamp.millisecondsSinceEpoch ||
                (remoteTs(d) == after.timestamp.millisecondsSinceEpoch &&
                    d.id.compareTo(after.docId) > 0),
          )
          .toList();
    }
    return docs.take(limit).toList();
  }

  /// Builds a FRESH coordinator pair over the same db ( = app restart).
  /// Reads all live closure state, so pre-seeded watermarks/rows are the
  /// resume source and [log] records this instance's transitions.
  RestoreCoordinator makeRestore(
    List<RestoreState> log, {
    Future<List<Bike>> Function(String)? snapshotBikes,
  }) {
    final c = RestoreCoordinator(
      hydrator: ReferenceDataHydrator(db, (collection, since) async {
        if (!referenceSucceeds) throw Exception('offline');
        if (collection == 'vehicles') return [_vehicle()];
        return [];
      }),
      pullCoordinator: FillUpPullCoordinator(
        db: db,
        pullPage: fakePages,
        listBikeIds: (_) async => snapshot.map((b) => b.bikeId).toList(),
        currentUid: () => currentUid,
        pageSize: 2,
      ),
      snapshotBikes: snapshotBikes ?? (_) async => snapshot,
      isReferencePresent: () async =>
          (await db.select(db.vehicles).get()).isNotEmpty,
      currentUid: () => currentUid,
    );
    c.addListener(() => log.add(c.state));
    return c;
  }

  // ---- instrumentation ----
  Future<int> fillUpCount() async => (await db.select(db.fillUps).get()).length;

  Future<List<String>> fillUpIds() async =>
      (await db.select(db.fillUps).get()).map((r) => r.id).toList()..sort();

  Future<Map<String, SyncWatermark>> watermarks() async {
    final rows = await db.select(db.syncWatermarks).get();
    return {for (final r in rows) r.scope: r};
  }

  Future<int> conflictCount() async =>
      (await db.select(db.syncConflicts).get()).length;

  Future<bool> catalogPresent() async =>
      (await db.select(db.vehicles).get()).isNotEmpty;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    remote = {};
    snapshot = [];
    currentUid = _uid;
    referenceSucceeds = true;
    killOnStampedFetch = null;
    stampedFetches = 0;
    flipUidWhenResumingBikeA = false;
  });

  tearDown(() => db.close());

  test(
    'OBJ1: complete fresh restore — exact counts, cursors, transitions',
    () async {
      // UID uid-1, bikes bike-a (5 docs) + bike-b (3 docs), pageSize 2.
      snapshot = [_bike('bike-a'), _bike('bike-b')];
      remote['bike-a'] = [
        for (var i = 1; i <= 5; i++)
          RemoteFillUpDoc(id: 'a$i', data: _fillUp(10.0 + i, i)),
      ];
      remote['bike-b'] = [
        for (var i = 1; i <= 3; i++)
          RemoteFillUpDoc(id: 'b$i', data: _fillUp(20.0 + i, 10 + i)),
      ];
      expect(await fillUpCount(), 0); // local rider data absent
      expect(await catalogPresent(), isFalse); // reference state absent
      expect(await watermarks(), isEmpty);

      final log = <RestoreState>[];
      await makeRestore(log).start(_uid);

      // Local count equals Firestore source count (5 + 3).
      expect(await fillUpCount(), 8);
      expect(await fillUpIds(), [
        'a1',
        'a2',
        'a3',
        'a4',
        'a5',
        'b1',
        'b2',
        'b3',
      ]);
      // Per-scope watermark cursors at the final document of each bike.
      final marks = await watermarks();
      expect(marks.keys.toSet(), {
        fillUpPullScope(_uid, 'bike-a'),
        fillUpPullScope(_uid, 'bike-b'),
      });
      final aMark = marks[fillUpPullScope(_uid, 'bike-a')]!;
      expect(aMark.lastDocId, 'a5');
      expect(
        aMark.lastTsMillis,
        _base.add(const Duration(hours: 5)).millisecondsSinceEpoch,
      );
      expect(aMark.legacyDone, isTrue);
      final bMark = marks[fillUpPullScope(_uid, 'bike-b')]!;
      expect(bMark.lastDocId, 'b3');
      expect(bMark.legacyDone, isTrue);
      // No conflicts on a clean restore.
      expect(await conflictCount(), 0);
      // Reference hydration occurred (catalog now present).
      expect(await catalogPresent(), isTrue);
      // completedEmpty never appeared during the active restore.
      expect(
        log.map((s) => s.status),
        isNot(contains(RestoreStatus.completedEmpty)),
      );
      expect(
        log.map((s) => s.stage).toSet(),
        containsAll([
          RestoreStage.reference,
          RestoreStage.bikes,
          RestoreStage.fillUps,
        ]),
      );
      expect(log.last.status, RestoreStatus.completed);
      expect(log.last.completedBikes, ['bike-a', 'bike-b']);
      expect(log.last.totalBikes, 2);
    },
  );

  test(
    'OBJ2: kill mid-restore resumes from durable watermarks, no dupes',
    () async {
      // Two bikes x 4 docs, pageSize 2: bike-a needs stamped fetches
      // s1 (fetch 1) + s2 (fetch 2) + s3-empty (fetch 3). Kill on fetch 2:
      // s1 committed (a1, a2 + cursor), s2 never served — the kill lands
      // DURING bike-a, after demonstrable partial progress.
      snapshot = [_bike('bike-a'), _bike('bike-b')];
      remote['bike-a'] = [
        for (var i = 1; i <= 4; i++)
          RemoteFillUpDoc(id: 'a$i', data: _fillUp(10.0 + i, i)),
      ];
      remote['bike-b'] = [
        for (var i = 1; i <= 4; i++)
          RemoteFillUpDoc(id: 'b$i', data: _fillUp(20.0 + i, 10 + i)),
      ];

      killOnStampedFetch = 2;
      final run1Log = <RestoreState>[];
      final run1 = makeRestore(run1Log);
      await run1.start(_uid);

      // Crash observed as run failure (a real kill would just be death;
      // either way the run did not complete and committed work survives).
      expect(run1.state.status, RestoreStatus.failed);
      expect(run1.state.error, contains('simulated process death'));
      // Partial progress durable: 2 rows + bike-a cursor at a2, nothing
      // for bike-b yet.
      expect(await fillUpCount(), 2);
      expect(await fillUpIds(), ['a1', 'a2']);
      var marks = await watermarks();
      expect(marks.keys, [fillUpPullScope(_uid, 'bike-a')]);
      expect(marks[fillUpPullScope(_uid, 'bike-a')]!.lastDocId, 'a2');
      expect(run1Log.last.status, isNot(RestoreStatus.completed));

      // Restart: discard coordinators, rebuild over the same db, kill off.
      killOnStampedFetch = null;
      stampedFetches = 0;
      final run2Log = <RestoreState>[];
      await makeRestore(run2Log).start(_uid);

      // Resumed (not restarted: bike-a's a1/a2 were NOT refetched — the
      // resumed fetch count for the whole second run is 1 s-page for
      // bike-a's remainder + bike-b's pages, i.e. no re-pull of committed
      // work) and complete with the exact source count, no duplicates.
      //
      // Resume proof in fetch counts: run 2 served exactly 5 stamped
      // fetches (bike-a remainder + empty terminator, bike-b two pages +
      // terminator). A from-scratch restart would need 6 (3 per bike).
      expect(stampedFetches, 5);
      expect(await fillUpCount(), 8);
      final ids = await fillUpIds();
      expect(ids, ['a1', 'a2', 'a3', 'a4', 'b1', 'b2', 'b3', 'b4']);
      expect(ids.toSet(), hasLength(8));
      expect(await conflictCount(), 0);
      marks = await watermarks();
      expect(marks[fillUpPullScope(_uid, 'bike-a')]!.lastDocId, 'a4');
      expect(marks[fillUpPullScope(_uid, 'bike-b')]!.lastDocId, 'b4');
      expect(run2Log.last.status, RestoreStatus.completed);
      expect(run2Log.last.status, isNot(RestoreStatus.completedEmpty));
      expect(run2Log.last.completedBikes, ['bike-a', 'bike-b']);
    },
  );

  test(
    'OBJ3: multi-bike order — sorted, per-bike progress, no early finish',
    () async {
      // Snapshot arrives unsorted; restore must impose sorted order.
      snapshot = [_bike('bike-c'), _bike('bike-a'), _bike('bike-b')];
      remote['bike-a'] = [
        RemoteFillUpDoc(id: 'a1', data: _fillUp(11, 1)),
        RemoteFillUpDoc(id: 'a2', data: _fillUp(12, 2)),
      ];
      remote['bike-b'] = [RemoteFillUpDoc(id: 'b1', data: _fillUp(21, 3))];
      remote['bike-c'] = [
        RemoteFillUpDoc(id: 'c1', data: _fillUp(31, 4)),
        RemoteFillUpDoc(id: 'c2', data: _fillUp(32, 5)),
      ];

      final log = <RestoreState>[];
      await makeRestore(log).start(_uid);

      // Bikes processed in sorted order with correct current-bike progress.
      final bikeProgress = log
          .where(
            (s) =>
                s.status == RestoreStatus.restoring &&
                s.stage == RestoreStage.fillUps,
          )
          .map((s) => s.currentBikeId)
          .toList();
      expect(bikeProgress, ['bike-a', 'bike-b', 'bike-c']);
      // One bike completing never completes the whole restore: exactly one
      // terminal completed emission, and it is the last transition.
      final terminals = log
          .where(
            (s) =>
                s.status == RestoreStatus.completed ||
                s.status == RestoreStatus.completedEmpty,
          )
          .toList();
      expect(terminals, hasLength(1));
      expect(log.last.status, RestoreStatus.completed);
      expect(log.last.completedBikes, ['bike-a', 'bike-b', 'bike-c']);
      expect(log.last.totalBikes, 3);
      // All histories restored (2 + 1 + 2).
      expect(await fillUpCount(), 5);
      expect(await fillUpIds(), ['a1', 'a2', 'b1', 'c1', 'c2']);
    },
  );

  test(
    'OBJ4: empty account — authoritative snapshot, empty only at the end',
    () async {
      snapshot = []; // first emission: genuinely no bikes

      final log = <RestoreState>[];
      await makeRestore(log).start(_uid);

      // The only terminal empty state, reached once, at the end.
      expect(log.map((s) => s.status).toList(), [
        RestoreStatus.restoring, // reference
        RestoreStatus.restoring, // bikes
        RestoreStatus.completedEmpty,
      ]);
      final done = log.last;
      expect(done.status, RestoreStatus.completedEmpty);
      expect(done.isComplete, isTrue);
      expect(done.totalBikes, 0);
      expect(done.completedBikes, isEmpty);
      expect(done.error, isNull);
      // Nothing local was conjured: no rows, no rider watermarks.
      expect(await fillUpCount(), 0);
      expect(await watermarks(), isEmpty);
    },
  );

  test(
    'OBJ5: reference failure is failed (not empty), preserves, retryable',
    () async {
      // Pre-existing local history must survive a failed restore.
      await db
          .into(db.fillUps)
          .insert(
            FillUpsCompanion.insert(
              id: 'local-1',
              timestamp: DateTime(2026, 9, 1, 10),
              litres: 9.0,
              odometerKm: 4000,
              updatedAt: DateTime(2026, 9, 1, 10),
            ),
          );
      referenceSucceeds = false; // offline + fresh device (no catalog)
      snapshot = [_bike('bike-a')];
      remote['bike-a'] = [RemoteFillUpDoc(id: 'a1', data: _fillUp(11, 1))];

      final log = <RestoreState>[];
      final coordinator = makeRestore(log);
      await coordinator.start(_uid);

      // Failed — never completedEmpty, nothing erased, nothing marked.
      expect(coordinator.state.status, RestoreStatus.failed);
      expect(coordinator.state.isComplete, isFalse);
      expect(coordinator.state.error, isNotNull);
      expect(await fillUpIds(), ['local-1']);
      expect(await watermarks(), isEmpty);

      // Retry remains possible: network back, same coordinator, no wipe.
      referenceSucceeds = true;
      await coordinator.start(_uid);
      expect(coordinator.state.status, RestoreStatus.completed);
      expect(await fillUpIds(), ['a1', 'local-1']);

      // Sign-out remains possible: with no session the coordinator fails
      // safe instead of wedging (the Slice 2 shell keeps its sign-out
      // action reachable on the failed screen).
      currentUid = null;
      await coordinator.start(_uid);
      expect(coordinator.state.status, RestoreStatus.failed);
    },
  );

  test(
    'OBJ6: mid-restore session change publishes no success for either uid',
    () async {
      // bike-a has 3 docs (pageSize 2): s1 commits a1/a2, s2 is a RESUMED
      // fetch — the seam flips the session to uid-B while serving it.
      snapshot = [_bike('bike-a')];
      remote['bike-a'] = [
        RemoteFillUpDoc(id: 'a1', data: _fillUp(11, 1)),
        RemoteFillUpDoc(id: 'a2', data: _fillUp(12, 2)),
        RemoteFillUpDoc(id: 'a3', data: _fillUp(13, 3)),
      ];
      flipUidWhenResumingBikeA = true;

      final run1Log = <RestoreState>[];
      final run1 = makeRestore(run1Log);
      await run1.start(_uid);

      // A's run failed — and crucially did NOT record bike-a as complete:
      // its remaining pages were dropped by the session change.
      expect(run1.state.status, RestoreStatus.failed);
      expect(run1.state.completedBikes, isNot(contains('bike-a')));
      // Committed prefix survives under A's durable watermark.
      expect(await fillUpIds(), ['a1', 'a2']);
      final marks = await watermarks();
      expect(marks[fillUpPullScope(_uid, 'bike-a')]!.lastDocId, 'a2');

      // B signs in over the same device: B's own snapshot restores B's own
      // data only. A local watermarks/rows are neither claimed nor wiped.
      expect(currentUid, 'uid-B');
      snapshot = [_bike('bike-bB')];
      remote['bike-bB'] = [RemoteFillUpDoc(id: 'bb1', data: _fillUp(31, 4))];
      flipUidWhenResumingBikeA = false;
      final runBLog = <RestoreState>[];
      await makeRestore(runBLog).start('uid-B');

      expect(runBLog.last.status, RestoreStatus.completed);
      expect(runBLog.last.completedBikes, ['bike-bB']);
      expect(runBLog.last.totalBikes, 1);
      expect(await fillUpIds(), ['a1', 'a2', 'bb1']);
      final after = await watermarks();
      expect(after[fillUpPullScope('uid-B', 'bike-bB')]!.lastDocId, 'bb1');
      // A's cursor untouched by B's run.
      expect(after[fillUpPullScope(_uid, 'bike-a')]!.lastDocId, 'a2');
      expect(await conflictCount(), 0);
    },
  );

  test(
    'OBJ7: returning device — cached catalog, only missing history pulled',
    () async {
      // Phase 1 (fresh run): full restore of bike-a (4 docs).
      snapshot = [_bike('bike-a')];
      remote['bike-a'] = [
        for (var i = 1; i <= 4; i++)
          RemoteFillUpDoc(id: 'a$i', data: _fillUp(10.0 + i, i)),
      ];
      await makeRestore(<RestoreState>[]).start(_uid);
      expect(await fillUpCount(), 4);
      final before = await watermarks();
      expect(before[fillUpPullScope(_uid, 'bike-a')]!.lastDocId, 'a4');

      // Phase 2 (returning, offline): two NEW remote docs appear, the
      // reference refresh fails, the cached catalog must carry the run.
      remote['bike-a'] = [
        for (var i = 1; i <= 6; i++)
          RemoteFillUpDoc(id: 'a$i', data: _fillUp(10.0 + i, i)),
      ];
      referenceSucceeds = false;
      final log = <RestoreState>[];
      await makeRestore(log).start(_uid);

      expect(log.last.status, RestoreStatus.completed);
      // Only the missing history was acquired: 4 + 2, no duplicates.
      expect(await fillUpCount(), 6);
      final ids = await fillUpIds();
      expect(ids, ['a1', 'a2', 'a3', 'a4', 'a5', 'a6']);
      expect(ids.toSet(), hasLength(6));
      final after = await watermarks();
      expect(after[fillUpPullScope(_uid, 'bike-a')]!.lastDocId, 'a6');
      expect(await conflictCount(), 0);
      // Cached catalog intact (refresh failure never wipes reference).
      expect(await catalogPresent(), isTrue);
    },
  );

  test('OBJ8: mid-fillUps failure retries to exact counts, no dupes', () async {
    // bike-a restores fully, then bike-b's malformed doc aborts the run.
    snapshot = [_bike('bike-a'), _bike('bike-b')];
    remote['bike-a'] = [
      RemoteFillUpDoc(id: 'a1', data: _fillUp(11, 1)),
      RemoteFillUpDoc(id: 'a2', data: _fillUp(12, 2)),
    ];
    remote['bike-b'] = const [
      RemoteFillUpDoc(id: 'bad', data: {'timestamp': 1}),
    ];

    final log = <RestoreState>[];
    final coordinator = makeRestore(log);
    await coordinator.start(_uid);

    // Failure observable with committed prefix intact.
    expect(coordinator.state.status, RestoreStatus.failed);
    expect(coordinator.state.error, isNotNull);
    expect(coordinator.state.completedBikes, ['bike-a']);
    expect(await fillUpIds(), ['a1', 'a2']);
    expect(
      (await watermarks())[fillUpPullScope(_uid, 'bike-a')]!.lastDocId,
      'a2',
    );
    expect(await conflictCount(), 0);

    // Retry without clearing local data: remote fixed, same coordinator.
    remote['bike-b'] = [
      RemoteFillUpDoc(id: 'b1', data: _fillUp(21, 3)),
      RemoteFillUpDoc(id: 'b2', data: _fillUp(22, 4)),
    ];
    await coordinator.start(_uid);

    expect(coordinator.state.status, RestoreStatus.completed);
    expect(await fillUpCount(), 4);
    final ids = await fillUpIds();
    expect(ids, ['a1', 'a2', 'b1', 'b2']);
    expect(ids.toSet(), hasLength(4));
    expect(
      (await watermarks())[fillUpPullScope(_uid, 'bike-b')]!.lastDocId,
      'b2',
    );
    expect(await conflictCount(), 0);
  });

  test(
    'OBJ9 (Slice 5): offline returning device never completes empty, history untouched',
    () async {
      // The Slice 4 physical defect: a populated returning device,
      // relaunched offline, saw the stream seam resolve [] and completed
      // empty over its own history. With the server-confirmed seam the
      // discovery read throws instead — the run fails, rows and
      // watermarks survive exactly, and no watermark is invented.
      snapshot = [_bike('bike-a')];
      remote['bike-a'] = [
        RemoteFillUpDoc(id: 'a1', data: _fillUp(11, 1)),
        RemoteFillUpDoc(id: 'a2', data: _fillUp(12, 2)),
      ];
      await makeRestore(<RestoreState>[]).start(_uid);
      expect(await fillUpCount(), 2);
      final marksBefore = await watermarks();
      expect(marksBefore.keys, [fillUpPullScope(_uid, 'bike-a')]);

      // Offline relaunch: fresh coordinators, same db, server unreachable.
      final log = <RestoreState>[];
      final offline = makeRestore(
        log,
        snapshotBikes: (_) => throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
          message: 'offline',
        ),
      );
      await offline.start(_uid);

      expect(offline.state.status, RestoreStatus.failed);
      expect(offline.state.isComplete, isFalse);
      expect(
        log.map((s) => s.status),
        isNot(contains(RestoreStatus.completedEmpty)),
      );
      // Existing history untouched, watermarks unmoved, nothing invented.
      expect(await fillUpIds(), ['a1', 'a2']);
      final marksAfter = await watermarks();
      expect(marksAfter.keys, [fillUpPullScope(_uid, 'bike-a')]);
      expect(
        marksAfter[fillUpPullScope(_uid, 'bike-a')]!.lastDocId,
        marksBefore[fillUpPullScope(_uid, 'bike-a')]!.lastDocId,
      );
      expect(await conflictCount(), 0);

      // Reconnect heals with an explicit new start: same rows, completed.
      final healed = <RestoreState>[];
      await makeRestore(healed).start(_uid);
      expect(healed.last.status, RestoreStatus.completed);
      expect(await fillUpCount(), 2);
    },
  );
}
