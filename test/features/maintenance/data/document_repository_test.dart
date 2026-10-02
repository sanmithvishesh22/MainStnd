// T-311 — DocumentRepository (local-first) tests.
//
// In-memory Drift database, real repository. No Firestore, no network.
// Mirrors service_record_repository_test.dart deliberately: create/commit,
// validation, ownership isolation, queue shape, restart survival.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/maintenance/data/document_repository.dart';
import 'package:mainstnd/features/maintenance/domain/models/vehicle_document.dart';
import 'package:uuid/uuid.dart';

VehicleDocument _doc({
  String? id,
  DocumentType type = DocumentType.puc,
  String number = 'PUC 12-AB 3456',
  DateTime? issueDate,
  DateTime? expiryDate,
  String? claimNumber,
}) => VehicleDocument(
  id: id ?? const Uuid().v4(),
  type: type,
  number: number,
  issueDate: issueDate ?? DateTime(2026, 1, 10),
  expiryDate: expiryDate ?? DateTime(2026, 7, 10),
  claimNumber: claimNumber,
  issuer: 'Auth Motors',
  photoUrls: const [],
);

void main() {
  late AppDatabase db;
  late DocumentRepository repo;
  late int drainsRequested;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    drainsRequested = 0;
    repo = DocumentRepository(
      db,
      onSyncEnqueued: () => drainsRequested++,
    );
  });

  tearDown(() => db.close());

  Future<List<SyncQueueEntryRow>> queueRows() =>
      db.select(db.syncQueueEntries).get();

  test('valid creation persists the row exactly as entered', () async {
    await repo.create(
      document: _doc(number: 'MH 02 XY 1234'),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    final rows = await db.select(db.riderDocuments).get();
    expect(rows, hasLength(1));
    final row = rows.single;
    expect(row.bikeId, 'bike-1');
    expect(row.docType, 'puc');
    // Character-for-character: spaces and case preserved.
    expect(row.docNumber, 'MH 02 XY 1234');
    expect(row.issueDate, DateTime(2026, 1, 10));
    expect(row.expiryDate, DateTime(2026, 7, 10));
    expect(row.issuer, 'Auth Motors');
    expect(row.pendingSync, isTrue);
    expect(row.authoritativeUpdatedAt, isNull);
  });

  test('insurance stores its claim number', () async {
    await repo.create(
      document: _doc(
        type: DocumentType.insurance,
        number: 'POL 98765',
        claimNumber: 'CLM-001',
      ),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    final row = (await db.select(db.riderDocuments).get()).single;
    expect(row.docType, 'insurance');
    expect(row.claimNumber, 'CLM-001');
  });

  test('creation enqueues one document push and one drain', () async {
    await repo.create(
      document: _doc(),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    final rows = await queueRows();
    expect(rows, hasLength(1));
    final entry = rows.single;
    expect(entry.entityType, 'document');
    expect(entry.ownerUid, 'uid-1');
    expect(entry.parentPath, 'users/uid-1/bikes/bike-1');
    expect(entry.syncStatus, 'pending');
    expect(drainsRequested, 1);
  });

  test('expiry before issue is rejected and writes nothing', () async {
    try {
      await repo.create(
        document: _doc(
          issueDate: DateTime(2026, 7, 10),
          expiryDate: DateTime(2026, 7, 10),
        ),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
      fail('expected InvalidDocumentException');
    } on InvalidDocumentException catch (e) {
      expect(e.message, contains('expiry date must be after'));
    }

    expect(await db.select(db.riderDocuments).get(), isEmpty);
    expect(await queueRows(), isEmpty);
    expect(drainsRequested, 0);
  });

  test('empty number is rejected and writes nothing', () async {
    try {
      await repo.create(
        document: _doc(number: '   '),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
      fail('expected InvalidDocumentException');
    } on InvalidDocumentException {
      // Expected.
    }

    expect(await db.select(db.riderDocuments).get(), isEmpty);
  });

  test('insurance without a claim number is rejected', () async {
    try {
      await repo.create(
        document: _doc(type: DocumentType.insurance),
        bikeId: 'bike-1',
        ownerUid: 'uid-1',
      );
      fail('expected InvalidDocumentException');
    } on InvalidDocumentException catch (e) {
      expect(e.message, contains('claim number'));
    }

    expect(await db.select(db.riderDocuments).get(), isEmpty);
  });

  test('odd but valid numbers are stored untouched', () async {
    const odd = 'aB- 12/xY  ';
    await repo.create(
      document: _doc(number: odd),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    expect(
      (await db.select(db.riderDocuments).get()).single.docNumber,
      odd,
    );
  });

  test('rows survive restart and stay attributable', () async {
    await repo.create(
      document: _doc(),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    // Same database, fresh repository = process restart.
    final fresh = DocumentRepository(db);
    final rows = await fresh.readByBike('bike-1');
    expect(rows, hasLength(1));
    expect(rows.single.number, 'PUC 12-AB 3456');
  });

  test('other owner rows are untouched by this owner writes', () async {
    await repo.create(
      document: _doc(),
      bikeId: 'bike-1',
      ownerUid: 'uid-A',
    );

    expect(
      (await queueRows()).map((r) => r.ownerUid).toSet(),
      {'uid-A'},
    );
    expect(await DocumentRepository(db).readByBike('bike-1'), hasLength(1));
  });

  test('readByBike orders nearest-expiry first', () async {
    await repo.create(
      document: _doc(expiryDate: DateTime(2027, 1, 1)),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );
    await repo.create(
      document: _doc(expiryDate: DateTime(2026, 7, 10)),
      bikeId: 'bike-1',
      ownerUid: 'uid-1',
    );

    final rows = await repo.readByBike('bike-1');
    expect(rows.map((r) => r.expiryDate.month).toList(), [7, 1]);
    final watched = await repo.watchByBike('bike-1').first;
    expect(watched.map((r) => r.expiryDate.month).toList(), [7, 1]);
  });

  group('expiry state (T-315 handoff shape)', () {
    final now = DateTime(2026, 6, 1, 12);

    test('daysUntilExpiry counts whole days, negative when expired', () {
      final doc = _doc(expiryDate: DateTime(2026, 6, 4, 12));
      expect(doc.daysUntilExpiry(now), 3);
      expect(_doc(expiryDate: DateTime(2026, 5, 30)).daysUntilExpiry(now),
          lessThan(0));
    });

    test('isExpired is false exactly at the boundary', () {
      expect(_doc(expiryDate: DateTime(2026, 6, 2)).isExpired(now), isFalse);
      expect(_doc(expiryDate: DateTime(2026, 6, 1, 12)).isExpired(now), isTrue);
    });

    test('isExpiringWithin is inclusive and excludes the expired', () {
      expect(
        _doc(expiryDate: DateTime(2026, 6, 4, 12))
            .isExpiringWithin(now, const Duration(days: 3)),
        isTrue,
      );
      expect(
        _doc(expiryDate: DateTime(2026, 6, 5))
            .isExpiringWithin(now, const Duration(days: 3)),
        isFalse,
      );
      expect(
        _doc(expiryDate: DateTime(2026, 5, 30))
            .isExpiringWithin(now, const Duration(days: 30)),
        isFalse,
      );
    });
  });

  group('fromMap', () {
    test('unknown docType aborts loudly', () {
      expect(
        () => VehicleDocument.fromMap('d1', {
          'docType': 'passport',
          'docNumber': 'X',
          'issueDate': DateTime(2026, 1, 1),
          'expiryDate': DateTime(2027, 1, 1),
        }),
        throwsFormatException,
      );
    });

    test('round-trips exact strings and optionals', () {
      final doc = VehicleDocument.fromMap('d1', {
        'docType': 'registration',
        'docNumber': 'Ka 05 MJ 4321',
        'issueDate': DateTime(2025, 3, 1),
        'expiryDate': DateTime(2040, 3, 1),
        'issuer': 'RTO',
        'photoUrls': ['a', 'b'],
      });
      expect(doc.number, 'Ka 05 MJ 4321');
      expect(doc.photoUrls, ['a', 'b']);
      final map = doc.toFirestore();
      expect(map['docNumber'], 'Ka 05 MJ 4321');
      expect(map.containsKey('claimNumber'), isFalse);
    });
  });
}
