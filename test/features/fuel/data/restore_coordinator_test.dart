// RestoreCoordinator tests (T-302 Slice 1, D1–D6).
//
// In-memory Drift database, real ReferenceDataHydrator (stub fetcher) and
// real FillUpPullCoordinator (scripted page source). No Firestore, no
// network. Bike snapshots are plain Bike values (no repository).

import 'dart:async';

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

Map<String, dynamic> _fillUp(double litres, DateTime updatedAt) => {
  'timestamp': DateTime(2026, 9, 1, 10),
  'litres': litres,
  'odometerKm': 5000,
  'isFullTank': true,
  'updatedAt': Timestamp.fromDate(updatedAt),
};

Bike _bike(String id) =>
    Bike(bikeId: id, vehicleId: 'ktm_390_duke_399', currentOdometer: 0);

void main() {
  late AppDatabase db;
  late Map<String, List<RemoteFillUpDoc>> pages;
  late List<Bike> snapshot;
  late String? currentUid;
  late bool referenceSucceeds;
  late RestoreCoordinator coordinator;
  late List<RestoreState> emitted;

  Future<List<RemoteFillUpDoc>> fakePages({
    required String uid,
    required String bikeId,
    required int limit,
    PullCursor? after,
    bool legacyOnly = false,
    String? legacyAfterId,
  }) async {
    List<RemoteFillUpDoc> docs = [...(pages[bikeId] ?? [])];
    if (legacyOnly) return const [];
    int ts(RemoteFillUpDoc d) {
      final raw = d.data['updatedAt'];
      if (raw is Timestamp) return raw.millisecondsSinceEpoch;
      return 0;
    }

    docs.sort((a, b) {
      final c = ts(a).compareTo(ts(b));
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    if (after != null) {
      docs = docs
          .where(
            (d) =>
                ts(d) > after.timestamp.millisecondsSinceEpoch ||
                (ts(d) == after.timestamp.millisecondsSinceEpoch &&
                    d.id.compareTo(after.docId) > 0),
          )
          .toList();
    }
    return docs.take(limit).toList();
  }

  RestoreCoordinator makeCoordinator({
    Future<List<Bike>> Function(String)? snapshotBikes,
    Duration? discoveryTimeout,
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
      ),
      // Default mirrors production (Slice 5 fix): the server-confirmed
      // read; tests override it to simulate unreachable/timeout.
      snapshotBikes: snapshotBikes ?? (_) async => snapshot,
      isReferencePresent: () async =>
          (await db.select(db.vehicles).get()).isNotEmpty,
      currentUid: () => currentUid,
      discoveryTimeout: discoveryTimeout ?? const Duration(seconds: 15),
    );
    emitted = [];
    c.addListener(() => emitted.add(c.state));
    return c;
  }

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    pages = {};
    snapshot = [];
    currentUid = 'uid-1';
    referenceSucceeds = true;
    coordinator = makeCoordinator();
  });

  tearDown(() => db.close());

  final t1 = DateTime.utc(2026, 9, 10, 10);

  test('initial state is notStarted', () {
    expect(coordinator.state.status, RestoreStatus.notStarted);
    expect(coordinator.state.isComplete, isFalse);
    expect(emitted, isEmpty);
  });

  test('successful multi-bike restore in deterministic order', () async {
    snapshot = [_bike('bike-b'), _bike('bike-a')];
    pages['bike-a'] = [RemoteFillUpDoc(id: 'a1', data: _fillUp(10, t1))];
    pages['bike-b'] = [RemoteFillUpDoc(id: 'b1', data: _fillUp(20, t1))];

    await coordinator.start('uid-1');

    final state = coordinator.state;
    expect(state.status, RestoreStatus.completed);
    expect(state.isComplete, isTrue);
    expect(state.totalBikes, 2);
    expect(state.completedBikes, ['bike-a', 'bike-b']);
    expect(state.currentBikeId, isNull);
    expect(state.error, isNull);

    // Both bikes' history landed through the reused pull path.
    expect((await db.select(db.fillUps).get()).map((r) => r.id).toSet(), {
      'a1',
      'b1',
    });
    // Progress passed through restoring with per-bike identity.
    final restoring = emitted.where((s) => s.status == RestoreStatus.restoring);
    expect(restoring.map((s) => s.stage).toSet(), {
      RestoreStage.reference,
      RestoreStage.bikes,
      RestoreStage.fillUps,
    });
    expect(
      restoring
          .where((s) => s.stage == RestoreStage.fillUps)
          .map((s) => s.currentBikeId)
          .toSet(),
      {'bike-a', 'bike-b'},
    );
  });

  test('completedEmpty when the account owns no bikes', () async {
    snapshot = [];

    await coordinator.start('uid-1');

    expect(coordinator.state.status, RestoreStatus.completedEmpty);
    expect(coordinator.state.isComplete, isTrue);
    expect(coordinator.state.totalBikes, 0);
  });

  test(
    'failed reference stage is observable, nothing marked complete',
    () async {
      referenceSucceeds = false;
      snapshot = [_bike('bike-a')];

      await coordinator.start('uid-1');

      final state = coordinator.state;
      expect(state.status, RestoreStatus.failed);
      expect(state.isComplete, isFalse);
      expect(state.error, isNotNull);
      expect(await db.select(db.fillUps).get(), isEmpty);
    },
  );

  test('pull failure does not become success', () async {
    snapshot = [_bike('bike-a')];
    pages['bike-a'] = const []; // replaced below with malformed doc
    // Malformed remote document: fromMap throws, pull aborts loudly.
    pages['bike-a'] = const [
      RemoteFillUpDoc(id: 'bad', data: {'timestamp': 1}),
    ];

    await coordinator.start('uid-1');

    expect(coordinator.state.status, RestoreStatus.failed);
    expect(coordinator.state.error, isNotNull);
    expect(coordinator.state.completedBikes, isEmpty);
  });

  test('re-entry after kill resumes safely (idempotent rerun)', () async {
    snapshot = [_bike('bike-a')];
    pages['bike-a'] = [RemoteFillUpDoc(id: 'a1', data: _fillUp(10, t1))];

    await coordinator.start('uid-1');
    expect(coordinator.state.status, RestoreStatus.completed);
    // Second run (relaunch after kill): same result, no duplicates.
    await coordinator.start('uid-1');
    expect(coordinator.state.status, RestoreStatus.completed);
    expect(await db.select(db.fillUps).get(), hasLength(1));
  });

  test('overlapping starts join a single execution', () async {
    snapshot = [_bike('bike-a')];
    final f1 = coordinator.start('uid-1');
    final f2 = coordinator.start('uid-1');
    expect(identical(f1, f2), isTrue);
    await Future.wait([f1, f2]);
    expect(coordinator.state.status, RestoreStatus.completed);
  });

  test('UID change before completion prevents success', () async {
    snapshot = [_bike('bike-a')];
    pages['bike-a'] = [RemoteFillUpDoc(id: 'a1', data: _fillUp(10, t1))];
    currentUid = 'uid-other';

    await coordinator.start('uid-1');

    // The run must not complete for uid-1, and must not mark uid-other
    // restored either: resolution requires an explicit new start.
    expect(coordinator.state.isComplete, isFalse);
    expect(coordinator.state.status, RestoreStatus.failed);
  });

  test('reference failure blocks fill-up work (order enforced)', () async {
    referenceSucceeds = false;
    snapshot = [_bike('bike-a')];
    pages['bike-a'] = [RemoteFillUpDoc(id: 'a1', data: _fillUp(10, t1))];
    await coordinator.start('uid-1');
    // Order enforced: no fill-up work ran after reference failed.
    expect(await db.select(db.fillUps).get(), isEmpty);
  });

  test(
    'server discovery failure is failed, never completedEmpty (Slice 5)',
    () async {
      // Physical defect: offline, the stream seam resolved [] and the run
      // completed empty over a populated account. The server-confirmed
      // seam throws instead — the run must fail with nothing pulled and
      // no watermark invented.
      snapshot = [_bike('bike-a')];
      pages['bike-a'] = [RemoteFillUpDoc(id: 'a1', data: _fillUp(10, t1))];
      final c = makeCoordinator(
        snapshotBikes: (_) => throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
          message: 'offline',
        ),
      );

      await c.start('uid-1');

      expect(c.state.status, RestoreStatus.failed);
      expect(c.state.isComplete, isFalse);
      expect(
        emitted.map((s) => s.status),
        isNot(contains(RestoreStatus.completedEmpty)),
      );
      expect(await db.select(db.fillUps).get(), isEmpty);
      expect(await db.select(db.syncWatermarks).get(), isEmpty);
    },
  );

  test(
    'server discovery timeout fails bounded, never completedEmpty',
    () async {
      // A discovery read that never resolves (hanging server read) must
      // trip the coordinator bound and fail — not wait forever, and never
      // resolve into an empty snapshot on its own.
      snapshot = [_bike('bike-a')];
      final c = makeCoordinator(
        discoveryTimeout: const Duration(milliseconds: 50),
        snapshotBikes: (_) => Completer<List<Bike>>().future,
      );

      await c.start('uid-1');

      expect(c.state.status, RestoreStatus.failed);
      expect(c.state.isComplete, isFalse);
      expect(
        emitted.map((s) => s.status),
        isNot(contains(RestoreStatus.completedEmpty)),
      );
      expect(await db.select(db.fillUps).get(), isEmpty);
    },
  );

  test('populated catalog + failed refresh proceeds (offline cache)', () async {
    // Returning device, offline: the hydrator keeps its cache by design
    // (T-102) and the run must use it rather than fail. The seeded
    // catalog stands in for a previous launch's persisted reference data.
    await db
        .into(db.vehicles)
        .insert(
          VehiclesCompanion.insert(
            vehicleId: 'cached-vehicle',
            brand: 'Cached',
            model: 'Bike',
            category: 'motorcycle',
            engineDisplacement: 100.0,
            fuelType: 'petrol',
            emissionStandard: 'BS6',
            buildType: 'CKD',
            generation: 'Gen',
            productionFrom: 2020,
            market: 'India',
            status: 'current',
            verificationStatus: 'verified',
            source: const <String, dynamic>{},
            lastVerified: '2026-09-01',
          ),
        );
    referenceSucceeds = false;
    snapshot = [_bike('bike-a')];
    pages['bike-a'] = [RemoteFillUpDoc(id: 'a1', data: _fillUp(10, t1))];

    await coordinator.start('uid-1');

    expect(coordinator.state.status, RestoreStatus.completed);
    expect(await db.select(db.fillUps).get(), hasLength(1));
  });

  test('snapshot authority: late arrivals never reopen a restore', () async {
    // The run consumes exactly one authoritative snapshot: bikes that
    // appear after the snapshot (second stream emission in production)
    // belong to a later run, not this one.
    var calls = 0;
    snapshot = [];
    final c = RestoreCoordinator(
      hydrator: ReferenceDataHydrator(db, (collection, since) async {
        if (collection == 'vehicles') return [_vehicle()];
        return [];
      }),
      pullCoordinator: FillUpPullCoordinator(
        db: db,
        pullPage: fakePages,
        listBikeIds: (_) async => const [],
        currentUid: () => 'uid-1',
      ),
      snapshotBikes: (_) async {
        calls++;
        return snapshot;
      },
      isReferencePresent: () async =>
          (await db.select(db.vehicles).get()).isNotEmpty,
      currentUid: () => 'uid-1',
    );

    await c.start('uid-1');
    expect(c.state.status, RestoreStatus.completedEmpty);
    expect(calls, 1);

    // A bike "arriving" after completion changes nothing until an
    // explicit new start.
    snapshot = [_bike('late-bike')];
    expect(c.state.status, RestoreStatus.completedEmpty);
    expect(calls, 1);
  });

  test('different UID cannot inherit local restored state', () async {
    // UID A's rows sit in the local DB (previous session that was never
    // wiped — the regression case). A run started for UID B must neither
    // report them as B's restore nor mark B complete off their back.
    await db
        .into(db.fillUps)
        .insert(
          FillUpsCompanion.insert(
            id: 'a-row',
            timestamp: DateTime(2026, 9, 1, 10),
            litres: 10.0,
            odometerKm: 5000,
            updatedAt: DateTime(2026, 9, 1, 10),
          ),
        );
    // B owns nothing remotely.
    snapshot = [];
    currentUid = 'uid-B'; // signed in as B, A's rows linger locally.

    await coordinator.start('uid-B');

    // B's run completed empty on its own (empty) snapshot...
    expect(coordinator.state.status, RestoreStatus.completedEmpty);
    // ...while A's row sits untouched and unattributed to B.
    expect((await db.select(db.fillUps).get()).map((r) => r.id), ['a-row']);
    // No B-scoped watermark cursor was conjured from A's data: the
    // empty-snapshot path completes without running a sweep at all, so
    // the run attributed nothing to B and wrote nothing for B.
    final marks = await db.select(db.syncWatermarks).get();
    expect(marks.where((m) => m.ownerUid == 'uid-B'), isEmpty);
  });

  test('optional service leg runs per bike during restore (T-305)',
      () async {
    // The leg is a plain function seam (no cross-feature import): the
    // composition root supplies the maintenance pull. Here a recorder
    // proves restore invokes it once per restored bike, in order.
    snapshot = [_bike('bike-b'), _bike('bike-a')];
    final pulled = <String>[];
    final withServices = RestoreCoordinator(
      hydrator: ReferenceDataHydrator(db, (collection, since) async {
        if (collection == 'vehicles') return [_vehicle()];
        return [];
      }),
      pullCoordinator: FillUpPullCoordinator(
        db: db,
        pullPage: fakePages,
        listBikeIds: (_) async => snapshot.map((b) => b.bikeId).toList(),
        currentUid: () => currentUid,
      ),
      snapshotBikes: (_) async => snapshot,
      isReferencePresent: () async =>
          (await db.select(db.vehicles).get()).isNotEmpty,
      currentUid: () => currentUid,
      pullServiceBike: (uid, bikeId) async {
        pulled.add('$uid/$bikeId');
      },
    );

    await withServices.start('uid-1');

    expect(withServices.state.status, RestoreStatus.completed);
    expect(pulled, ['uid-1/bike-a', 'uid-1/bike-b']);
  });

  test('optional document leg runs per bike during restore (T-311)',
      () async {
    // Same seam shape as the service leg: recorder proves per-bike
    // invocation in sorted order.
    snapshot = [_bike('bike-b'), _bike('bike-a')];
    final pulled = <String>[];
    final withDocuments = RestoreCoordinator(
      hydrator: ReferenceDataHydrator(db, (collection, since) async {
        if (collection == 'vehicles') return [_vehicle()];
        return [];
      }),
      pullCoordinator: FillUpPullCoordinator(
        db: db,
        pullPage: fakePages,
        listBikeIds: (_) async => snapshot.map((b) => b.bikeId).toList(),
        currentUid: () => currentUid,
      ),
      snapshotBikes: (_) async => snapshot,
      isReferencePresent: () async =>
          (await db.select(db.vehicles).get()).isNotEmpty,
      currentUid: () => currentUid,
      pullDocumentBike: (uid, bikeId) async {
        pulled.add('$uid/$bikeId');
      },
    );

    await withDocuments.start('uid-1');

    expect(withDocuments.state.status, RestoreStatus.completed);
    expect(pulled, ['uid-1/bike-a', 'uid-1/bike-b']);
  });
}
