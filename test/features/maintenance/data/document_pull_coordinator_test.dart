// T-311 — DocumentPullCoordinator tests.
//
// In-memory Drift database with a scripted page source. No Firestore, no
// network. Mirrors the service pull contract: watermark = last committed
// cursor, absence never deletes, legacy epoch ordering, deterministic
// tie-break, single-flight, uid re-checks.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/maintenance/data/document_pull_coordinator.dart';
import 'package:mainstnd/features/maintenance/data/document_pull_source.dart';
import 'package:mainstnd/features/maintenance/data/document_repository.dart';
import 'package:mainstnd/features/maintenance/domain/models/vehicle_document.dart';
import 'package:uuid/uuid.dart';

Map<String, dynamic> _doc({
  required DateTime updatedAt,
  String docNumber = 'PUC 1',
}) => {
  'docType': 'puc',
  'docNumber': docNumber,
  'issueDate': DateTime(2026, 1, 10),
  'expiryDate': DateTime(2026, 7, 10),
  'updatedAt': Timestamp.fromDate(updatedAt.toUtc()),
};

void main() {
  late AppDatabase db;
  late Map<String, List<RemoteDocumentDoc>> pages;
  late String? currentUid;
  late DocumentPullCoordinator coordinator;

  Future<List<RemoteDocumentDoc>> fakePages({
    required String uid,
    required String bikeId,
    required int limit,
    DocumentPullCursor? after,
    bool legacyOnly = false,
    String? legacyAfterId,
  }) async {
    List<RemoteDocumentDoc> docs = [...(pages[bikeId] ?? [])];
    if (legacyOnly) return const [];
    int ts(RemoteDocumentDoc d) {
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
    coordinator = DocumentPullCoordinator(
      db: db,
      pullPage: fakePages,
      listBikeIds: (uid) async => ['bike-1'],
      currentUid: () => currentUid,
    );
  });

  tearDown(() => db.close());

  Future<void> seedLocal() {
    return DocumentRepository(db).create(
      document: VehicleDocument(
        id: const Uuid().v4(),
        type: DocumentType.puc,
        number: 'LOCAL 1',
        issueDate: DateTime(2026, 1, 10),
        expiryDate: DateTime(2026, 7, 10),
      ),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );
  }

  Future<String?> watermark() async {
    final wm = await (db.select(
      db.syncWatermarks,
    )..where((t) => t.scope.equals('documents/uid-1/bike-1')))
        .getSingleOrNull();
    return wm == null ? null : '${wm.lastTsMillis}:${wm.lastDocId}';
  }

  test('pull inserts remote rows and advances the watermark', () async {
    pages['bike-1'] = [
      RemoteDocumentDoc(
          id: 'd1', data: _doc(updatedAt: DateTime.utc(2026, 9, 21))),
    ];

    await coordinator.pullForUid('uid-1');

    final rows = await db.select(db.riderDocuments).get();
    expect(rows, hasLength(1));
    expect(rows.single.id, 'd1');
    expect(rows.single.docNumber, 'PUC 1');
    expect(rows.single.pendingSync, isFalse);
    expect(
        rows.single.authoritativeUpdatedAt?.toUtc(), DateTime.utc(2026, 9, 21));
    expect(await watermark(), isNotNull);
  });

  test('pull commits Timestamp issue/expiry dates (worker wire shape)',
      () async {
    // The exact shape a worker-written document carries: both dates
    // as Firestore Timestamps. Previously threw "missing date" and
    // aborted the restore (T315 fixture).
    pages['bike-1'] = [
      RemoteDocumentDoc(id: '2774dff0', data: {
        'docType': 'puc',
        'docNumber': 'T315PUC20261002A1',
        'issueDate':
            Timestamp.fromDate(DateTime.utc(2026, 10, 1, 18, 30)),
        'expiryDate':
            Timestamp.fromDate(DateTime.utc(2026, 10, 4, 18, 30)),
        'updatedAt': Timestamp.fromDate(DateTime.utc(2026, 10, 2, 14, 30)),
      }),
    ];

    await coordinator.pullForUid('uid-1');

    final rows = await db.select(db.riderDocuments).get();
    expect(rows, hasLength(1));
    expect(rows.single.docType, 'puc');
    expect(rows.single.docNumber, 'T315PUC20261002A1');
    expect(rows.single.issueDate.toUtc(), DateTime.utc(2026, 10, 1, 18, 30));
    expect(
        rows.single.expiryDate.toUtc(), DateTime.utc(2026, 10, 4, 18, 30));
    expect(rows.single.pendingSync, isFalse);
  });

  test('remote-newer replaces local and preserves the loser on conflict',
      () async {
    await seedLocal();
    final localId =
        (await db.select(db.riderDocuments).get()).single.id;
    pages['bike-1'] = [
      RemoteDocumentDoc(
        id: localId,
        data: _doc(updatedAt: DateTime.utc(2026, 9, 22), docNumber: 'NEWER'),
      ),
    ];

    await coordinator.pullForUid('uid-1');

    final rows = await db.select(db.riderDocuments).get();
    expect(rows, hasLength(1));
    expect(rows.single.docNumber, 'NEWER');
    final conflicts = await db.select(db.syncConflicts).get();
    expect(conflicts, hasLength(1));
    expect(conflicts.single.entityType, 'document');
    expect(conflicts.single.entityId, localId);
  });

  test('uid change mid-run aborts without committing', () async {
    pages['bike-1'] = [
      RemoteDocumentDoc(
          id: 'd1', data: _doc(updatedAt: DateTime.utc(2026, 9, 21))),
    ];
    currentUid = 'uid-2';

    await coordinator.pullForUid('uid-1');

    expect(await db.select(db.riderDocuments).get(), isEmpty);
    expect(await watermark(), isNull);
  });
}
