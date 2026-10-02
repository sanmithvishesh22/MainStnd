// T-305 — service_record queue processing tests.
//
// A real SyncQueueProcessor over an in-memory Drift database with a fully
// scripted backend transport (fake poster + fixed token). No Firestore,
// no network. Proves the extended entityType rides the existing
// selection/backoff/retry/ack machinery identically to fill_up.

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/sync/backend_sync_writer.dart';
import 'package:mainstnd/core/sync/sync_failure.dart';
import 'package:mainstnd/core/sync/sync_queue_processor.dart';
import 'package:mainstnd/features/maintenance/data/service_record_repository.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_record.dart';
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

ServiceRecord _record({int odometerKm = 5000}) => ServiceRecord(
  id: const Uuid().v4(),
  serviceType: 'Oil change',
  odometerKm: odometerKm,
  serviceDate: DateTime(2026, 9, 20, 10),
  costInr: 1200,
  maintenanceItems: const ['engineOil'],
);

void main() {
  late AppDatabase db;
  late List<http.BaseRequest> postCalls;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    postCalls = [];
  });

  tearDown(() => db.close());

  Future<void> seedService({String ownerUid = 'uid-1'}) {
    return ServiceRecordRepository(db).create(
      record: _record(),
      bikeId: 'bike-1',
      ownerUid: ownerUid,
    );
  }

  test('service_record is backend-routed like fill_up', () {
    expect(SyncQueueProcessor.isBackendRouted('service_record'), isTrue);
    expect(SyncQueueProcessor.isBackendRouted('fill_up'), isTrue);
    expect(SyncQueueProcessor.isBackendRouted('bike'), isFalse);
  });

  test('drain pushes service + metrics, acks queue, stamps authority',
      () async {
    await seedService();
    await _processor(db, postCalls).processPending('uid-1');

    // One POST per entry: service_record + rider_metrics.
    expect(postCalls, hasLength(2));
    final rows = await db.select(db.serviceRecords).get();
    expect(rows, hasLength(1));
    final row = rows.single;
    expect(row.pendingSync, isFalse);
    expect(row.authoritativeUpdatedAt?.toUtc(), DateTime.utc(2026, 9, 21, 10));
    expect(await db.select(db.syncQueueEntries).get(), isEmpty);
  });

  test('drained payload carries items and bike path', () async {
    await seedService();
    Map<String, dynamic>? servicePayload;
    final p = SyncQueueProcessor(
      db,
      (path, data) async {},
      backendWriter: BackendSyncWriter(
        config: BackendConfig(endpoint: Uri.parse('https://t.invalid/s')),
        tokenProvider: ({bool forceRefresh = false}) async => 'tok',
        poster: (req) async {
          final body =
              jsonDecode((req as http.Request).body) as Map<String, dynamic>;
          if (body['entityType'] == 'service_record') {
            servicePayload = Map<String, dynamic>.from(body['payload'] as Map);
          }
          return _okEcho(req);
        },
      ),
    );
    await p.processPending('uid-1');

    expect(servicePayload, isNotNull);
    expect(servicePayload!['serviceType'], 'Oil change');
    expect(servicePayload!['odometerKm'], 5000);
    expect(servicePayload!['maintenanceItems'], ['engineOil']);
  });

  test('genuine 403 moves the service entry to failed, keeps the row',
      () async {
    await seedService();
    await _processor(
      db,
      postCalls,
      posterFn: (_) async => http.Response('forbidden', 403),
    ).processPending('uid-1');

    final rows = await db.select(db.syncQueueEntries).get();
    // service_record terminal, metrics retried separately below.
    final service = rows.firstWhere((r) => r.entityType == 'service_record');
    expect(service.syncStatus, 'failed');
    expect(service.failureCode, SyncFailureCode.permissionDenied);
    expect(await db.select(db.serviceRecords).get(), hasLength(1));
  });

  test('transport failure stays retryable with frozen content', () async {
    await seedService();
    await _processor(
      db,
      postCalls,
      posterFn: (_) async => throw StateError('offline'),
    ).processPending('uid-1');

    final rows = await db.select(db.syncQueueEntries).get();
    expect(rows, hasLength(2));
    for (final r in rows) {
      expect(r.syncStatus, 'pending');
      expect(r.retryCount, 1);
      expect(r.failureCode, isNull);
    }
    expect(await db.select(db.serviceRecords).get(), hasLength(1));
  });

  test('other owner drain never touches this owner rows', () async {
    await seedService(ownerUid: 'uid-A');

    await _processor(db, postCalls).processPending('uid-B');

    expect(postCalls, isEmpty);
    expect(await db.select(db.syncQueueEntries).get(), hasLength(2));
    expect(
      (await db.select(db.serviceRecords).get()).single.pendingSync,
      isTrue,
    );
  });
}
