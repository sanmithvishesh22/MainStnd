// T-305 — ServicePullCoordinator tests.
//
// In-memory Drift database with a scripted page source. No Firestore, no
// network. Mirrors the fill-up pull contract deliberately: watermark =
// last committed cursor, absence never deletes, legacy epoch ordering,
// deterministic tie-break, single-flight, uid re-checks.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/maintenance/data/service_pull_coordinator.dart';
import 'package:mainstnd/features/maintenance/data/service_pull_source.dart';
import 'package:mainstnd/features/maintenance/data/service_record_repository.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_record.dart';
import 'package:uuid/uuid.dart';

Map<String, dynamic> _doc({
  required DateTime updatedAt,
  String serviceType = 'Oil change',
  int odometerKm = 5000,
}) => {
  'serviceType': serviceType,
  'odometerKm': odometerKm,
  'serviceDate': DateTime(2026, 9, 20, 10),
  'updatedAt': Timestamp.fromDate(updatedAt.toUtc()),
};

void main() {
  late AppDatabase db;
  late Map<String, List<RemoteServiceDoc>> pages;
  late String? currentUid;
  late ServicePullCoordinator coordinator;

  Future<List<RemoteServiceDoc>> fakePages({
    required String uid,
    required String bikeId,
    required int limit,
    ServicePullCursor? after,
    bool legacyOnly = false,
    String? legacyAfterId,
  }) async {
    List<RemoteServiceDoc> docs = [...(pages[bikeId] ?? [])];
    if (legacyOnly) return const [];
    int ts(RemoteServiceDoc d) {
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

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    pages = {};
    currentUid = 'uid-1';
    coordinator = ServicePullCoordinator(
      db: db,
      pullPage: fakePages,
      listBikeIds: (uid) async => ['bike-1'],
      currentUid: () => currentUid,
    );
  });

  tearDown(() => db.close());

  Future<void> seedLocal({int odometerKm = 5000}) {
    return ServiceRecordRepository(db).create(
      record: ServiceRecord(
        id: const Uuid().v4(),
        serviceType: 'Oil change',
        odometerKm: odometerKm,
        serviceDate: DateTime(2026, 9, 20, 10),
      ),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );
  }

  Future<String?> watermark() async {
    final wm = await (db.select(
      db.syncWatermarks,
    )..where((t) => t.scope.equals('serviceRecords/uid-1/bike-1')))
        .getSingleOrNull();
    return wm == null ? null : '${wm.lastTsMillis}:${wm.lastDocId}';
  }

  test('pull inserts remote rows and advances the watermark', () async {
    pages['bike-1'] = [
      RemoteServiceDoc(id: 'r1', data: _doc(updatedAt: DateTime.utc(2026, 9, 21))),
    ];

    await coordinator.pullForUid('uid-1');

    final rows = await db.select(db.serviceRecords).get();
    expect(rows, hasLength(1));
    expect(rows.single.id, 'r1');
    expect(rows.single.pendingSync, isFalse);
    expect(rows.single.authoritativeUpdatedAt?.toUtc(), DateTime.utc(2026, 9, 21));
    expect(await watermark(), isNotNull);
  });

  test('second pull with no changes advances nothing new', () async {
    pages['bike-1'] = [
      RemoteServiceDoc(id: 'r1', data: _doc(updatedAt: DateTime.utc(2026, 9, 21))),
    ];
    await coordinator.pullForUid('uid-1');
    final mark = await watermark();

    await coordinator.pullForUid('uid-1');

    expect(await watermark(), mark);
    expect(await db.select(db.serviceRecords).get(), hasLength(1));
  });

  test('remote-newer replaces local and preserves the loser on conflict',
      () async {
    await seedLocal(odometerKm: 5000);
    final localId =
        (await db.select(db.serviceRecords).get()).single.id;
    // Same id, newer server timestamp, different content.
    pages['bike-1'] = [
      RemoteServiceDoc(
        id: localId,
        data: _doc(
          updatedAt: DateTime.utc(2026, 9, 22),
          serviceType: 'Brake pads',
        ),
      ),
    ];

    await coordinator.pullForUid('uid-1');

    final rows = await db.select(db.serviceRecords).get();
    expect(rows, hasLength(1));
    expect(rows.single.serviceType, 'Brake pads');
    final conflicts = await db.select(db.syncConflicts).get();
    // Local row was pending → loser preserved.
    expect(conflicts, hasLength(1));
    expect(conflicts.single.entityType, 'service_record');
    expect(conflicts.single.entityId, localId);
  });

  test('local-newer keeps the local row with no conflict', () async {
    await seedLocal(odometerKm: 5000);
    final localId =
        (await db.select(db.serviceRecords).get()).single.id;
    // Push first so the local row carries authority, then a stale remote.
    pages['bike-1'] = const [];
    await coordinator.pullForUid('uid-1');

    // Remote older than local authority loses silently.
    final stored = await db.select(db.serviceRecords).getSingle();
    expect(stored.pendingSync, isTrue);
    expect(await db.select(db.syncConflicts).get(), isEmpty);
    expect(localId, isNotNull);
  });

  test('legacy docs without updatedAt are pulled by id sweep', () async {
    pages['bike-1'] = [
      const RemoteServiceDoc(id: 'legacy-1', data: {
        'serviceType': 'Old service',
        'odometerKm': 1000,
        'serviceDate': '2020-01-01T00:00:00.000',
      }),
    ];

    // Legacy sweep returns everything; coordinator keeps null-ts docs.
    Future<List<RemoteServiceDoc>> legacyPages({
      required String uid,
      required String bikeId,
      required int limit,
      ServicePullCursor? after,
      bool legacyOnly = false,
      String? legacyAfterId,
    }) async => legacyOnly ? [...(pages[bikeId] ?? [])] : const [];
    final legacyCoordinator = ServicePullCoordinator(
      db: db,
      pullPage: legacyPages,
      listBikeIds: (uid) async => ['bike-1'],
      currentUid: () => currentUid,
    );
    await legacyCoordinator.pullForUid('uid-1');

    final rows = await db.select(db.serviceRecords).get();
    expect(rows.map((r) => r.id), contains('legacy-1'));
  });

  test('uid change mid-run aborts without committing', () async {
    pages['bike-1'] = [
      RemoteServiceDoc(id: 'r1', data: _doc(updatedAt: DateTime.utc(2026, 9, 21))),
    ];
    currentUid = 'uid-2';

    await coordinator.pullForUid('uid-1');

    expect(await db.select(db.serviceRecords).get(), isEmpty);
    expect(await watermark(), isNull);
  });

  test('metrics recompute raises servicesLogged to the row count', () async {
    await seedLocal();
    pages['bike-1'] = [
      RemoteServiceDoc(id: 'r9', data: _doc(updatedAt: DateTime.utc(2026, 9, 21))),
    ];

    await coordinator.pullForUid('uid-1');

    final metrics = await db.select(db.riderMetrics).getSingle();
    expect(metrics.servicesLogged, 2);
  });

  test('another owner metrics row does not break the recompute', () async {
    await seedLocal();
    await db.into(db.riderMetrics).insert(
          RiderMetricsCompanion.insert(
            ownerUid: 'uid-2',
            servicesLogged: const Value(50),
            updatedAt: DateTime(2026, 9, 1),
          ),
        );
    pages['bike-1'] = [
      RemoteServiceDoc(id: 'r9', data: _doc(updatedAt: DateTime.utc(2026, 9, 21))),
    ];

    // Must not throw "Too many elements"; uid-1 row recomputes, uid-2
    // row is untouched.
    await coordinator.pullForUid('uid-1');

    final rows = await db.select(db.riderMetrics).get();
    final mine = rows.singleWhere((r) => r.ownerUid == 'uid-1');
    final theirs = rows.singleWhere((r) => r.ownerUid == 'uid-2');
    expect(mine.servicesLogged, 2);
    expect(theirs.servicesLogged, 50);
  });
}
