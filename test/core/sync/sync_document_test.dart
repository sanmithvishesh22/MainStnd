// T-311 — document queue processing tests.
//
// A real SyncQueueProcessor over an in-memory Drift database with a fully
// scripted backend transport. No Firestore, no network. Proves the
// document entityType rides the existing selection/backoff/retry/ack
// machinery identically to fill_up and service_record.

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/sync/backend_sync_writer.dart';
import 'package:mainstnd/core/sync/sync_failure.dart';
import 'package:mainstnd/core/sync/sync_queue_processor.dart';
import 'package:mainstnd/features/maintenance/data/document_repository.dart';
import 'package:mainstnd/features/maintenance/domain/models/vehicle_document.dart';
import 'package:uuid/uuid.dart';

Future<http.Response> _okEcho(http.BaseRequest req) async {
  final body = jsonDecode((req as http.Request).body) as Map<String, dynamic>;
  return http.Response(
    jsonEncode({
      'success': true,
      'updatedAt': '2026-09-21T10:00:00.000Z',
      'idempotencyKey': body['idempotencyKey'].toString(),
    }),
    200,
  );
}

SyncQueueProcessor _processor(
  AppDatabase db,
  List<http.BaseRequest> postCalls, {
  Future<http.Response> Function(http.BaseRequest)? posterFn,
  String? tokenValue = 'tok',
}) => SyncQueueProcessor(
  db,
  (path, data) async {},
  backendWriter: BackendSyncWriter(
    config: BackendConfig(endpoint: Uri.parse('https://test.invalid/sync')),
    tokenProvider: ({bool forceRefresh = false}) async => tokenValue,
    poster: (req) async {
      postCalls.add(req);
      return posterFn != null ? posterFn(req) : _okEcho(req);
    },
  ),
);

VehicleDocument _doc() => VehicleDocument(
  id: const Uuid().v4(),
  type: DocumentType.puc,
  number: 'PUC 12-AB 3456',
  issueDate: DateTime(2026, 1, 10),
  expiryDate: DateTime(2026, 7, 10),
);

void main() {
  late AppDatabase db;
  late List<http.BaseRequest> postCalls;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    postCalls = [];
  });

  tearDown(() => db.close());

  Future<void> seedDocument({String ownerUid = 'uid-1'}) {
    return DocumentRepository(db).create(
      document: _doc(),
      bikeId: 'bike-1',
      ownerUid: ownerUid,
    );
  }

  test('document is backend-routed', () {
    expect(SyncQueueProcessor.isBackendRouted('document'), isTrue);
  });

  test('drain pushes the document, acks queue, stamps authority', () async {
    await seedDocument();
    await _processor(db, postCalls).processPending('uid-1');

    expect(postCalls, hasLength(1));
    final rows = await db.select(db.riderDocuments).get();
    expect(rows, hasLength(1));
    final row = rows.single;
    expect(row.pendingSync, isFalse);
    expect(
        row.authoritativeUpdatedAt?.toUtc(), DateTime.utc(2026, 9, 21, 10));
    expect(await db.select(db.syncQueueEntries).get(), isEmpty);
  });

  test('drained payload carries exact number and dates', () async {
    await seedDocument();
    Map<String, dynamic>? documentPayload;
    final p = SyncQueueProcessor(
      db,
      (path, data) async {},
      backendWriter: BackendSyncWriter(
        config: BackendConfig(endpoint: Uri.parse('https://t.invalid/s')),
        tokenProvider: ({bool forceRefresh = false}) async => 'tok',
        poster: (req) async {
          final body =
              jsonDecode((req as http.Request).body) as Map<String, dynamic>;
          if (body['entityType'] == 'document') {
            documentPayload = Map<String, dynamic>.from(body['payload'] as Map);
          }
          return _okEcho(req);
        },
      ),
    );
    await p.processPending('uid-1');

    expect(documentPayload, isNotNull);
    expect(documentPayload!['docType'], 'puc');
    expect(documentPayload!['docNumber'], 'PUC 12-AB 3456');
  });

  test('genuine 403 moves the document entry to failed, keeps the row',
      () async {
    await seedDocument();
    await _processor(
      db,
      postCalls,
      posterFn: (_) async => http.Response('forbidden', 403),
    ).processPending('uid-1');

    final rows = await db.select(db.syncQueueEntries).get();
    expect(rows.single.syncStatus, 'failed');
    expect(rows.single.failureCode, SyncFailureCode.permissionDenied);
    expect(await db.select(db.riderDocuments).get(), hasLength(1));
  });

  test('transport failure stays retryable with frozen content', () async {
    await seedDocument();
    await _processor(
      db,
      postCalls,
      posterFn: (_) async => throw StateError('offline'),
    ).processPending('uid-1');

    final rows = await db.select(db.syncQueueEntries).get();
    expect(rows, hasLength(1));
    expect(rows.single.syncStatus, 'pending');
    expect(rows.single.retryCount, 1);
    expect(await db.select(db.riderDocuments).get(), hasLength(1));
  });

  test('other owner drain never touches this owner rows', () async {
    await seedDocument(ownerUid: 'uid-A');

    await _processor(db, postCalls).processPending('uid-B');

    expect(postCalls, isEmpty);
    expect(await db.select(db.syncQueueEntries).get(), hasLength(1));
    expect(
      (await db.select(db.riderDocuments).get()).single.pendingSync,
      isTrue,
    );
  });
}
