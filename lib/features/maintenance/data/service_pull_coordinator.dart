// T-305 — incremental service-record pull.
//
// Pulls users/{uid}/bikes/{bikeId}/serviceRecords per bike, commits each
// page locally BEFORE advancing that bike's watermark, and preserves
// losing local pending edits in SyncConflicts. Reads Firestore directly;
// the backend is the outbound write authority only.
//
// Ports FillUpPullCoordinator deliberately: same safety properties —
// watermark = last COMMITTED cursor; absence from a pull NEVER deletes
// local rows; legacy (null-timestamp) docs compare as epoch; equal
// authoritative timestamps resolve by deterministic content order;
// single-flight per uid; UID re-checked before every commit; sign-out
// wipe serializes through the same runRiderWrite mutex.

// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/models/service_record.dart';
import 'service_pull_source.dart';

/// Bounded page size: service history is sparse per bike; one page almost
/// always covers it. The bound exists so a pathological collection
/// cannot balloon memory.
const servicePullPageSize = 100;

/// Conflict reason stored on every preserved loser. Fixed string, never
/// parsed back into behavior.
const serviceConflictReasonRemoteNewer = 'remote-newer';

/// Scope identity for a bike's service-record watermark. Deterministic:
/// collection + owner + bike, so cursors can never cross bikes.
String servicePullScope(String uid, String bikeId) =>
    'serviceRecords/$uid/$bikeId';

/// Last-write-wins comparison key: authoritative millis, or epoch (0)
/// for legacy nulls on either side.
int _lwwMillis(DateTime? authoritative) =>
    authoritative?.millisecondsSinceEpoch ?? 0;

class ServicePullCoordinator {
  ServicePullCoordinator({
    required AppDatabase db,
    required ServicePageQuery pullPage,
    required Future<List<String>> Function(String uid) listBikeIds,
    required String? Function() currentUid,
    this.pageSize = servicePullPageSize,
    this.queryTimeout = const Duration(seconds: 15),
  }) : _db = db,
       _pullPage = pullPage,
       _listBikeIds = listBikeIds,
       _currentUid = currentUid;

  final AppDatabase _db;
  final ServicePageQuery _pullPage;
  final Future<List<String>> Function(String uid) _listBikeIds;
  final String? Function() _currentUid;
  final int pageSize;
  final Duration queryTimeout;

  /// One in-flight pull per uid (same keyed-Future pattern as the push
  /// processor's D5 single-flight). Overlapping triggers join rather
  /// than running a second execution.
  final Map<String, Future<void>> _inFlight = <String, Future<void>>{};

  Future<void> pullForUid(String uid) {
    return _inFlight[uid] ??= _run(uid).whenComplete(() {
      _inFlight.remove(uid);
    });
  }

  /// Pulls one bike's service records. Public for the restore
  /// orchestrator, which sequences bikes itself for progress; not
  /// single-flighted here — the caller serializes.
  Future<void> pullBike(String uid, String bikeId) =>
      _pullBike(uid, bikeId);

  Future<void> _run(String uid) async {
    if (_currentUid() != uid) return;
    final bikeIds = await _listBikeIds(uid).timeout(queryTimeout);
    for (final bikeId in bikeIds) {
      if (_currentUid() != uid) return;
      await _pullBike(uid, bikeId);
    }
  }

  Future<List<RemoteServiceDoc>> _page({
    required String uid,
    required String bikeId,
    required int limit,
    ServicePullCursor? after,
    bool legacyOnly = false,
    String? legacyAfterId,
  }) {
    // Offline Firestore reads hang (persistence disabled) rather than
    // throwing, so every page is deadline-bound: a stall aborts the run
    // with the watermark exactly where the last commit left it.
    return _pullPage(
      uid: uid,
      bikeId: bikeId,
      limit: limit,
      after: after,
      legacyOnly: legacyOnly,
      legacyAfterId: legacyAfterId,
    ).timeout(queryTimeout);
  }

  Future<void> _pullBike(String uid, String bikeId) async {
    final scope = servicePullScope(uid, bikeId);

    // Legacy sweep on EVERY run: id-ordered pages find docs that plain
    // ordered queries exclude (orderBy omits field-missing docs, and
    // isNull matches only explicit nulls). Only missing-timestamp docs
    // commit here; stamped docs in the same pages belong to the sweep
    // below. Crash-safe via idempotent re-sweep from the head next run.
    String? legacyAfter;
    while (true) {
      if (_currentUid() != uid) return;
      final legacyPage = await _page(
        uid: uid,
        bikeId: bikeId,
        limit: pageSize,
        legacyOnly: true,
        legacyAfterId: legacyAfter,
      );
      if (legacyPage.isEmpty) break;
      final legacyDocs =
          legacyPage.where((d) => _remoteTs(d) == null).toList();
      if (legacyDocs.isNotEmpty) {
        await _commitPage(uid, bikeId, scope, legacyDocs,
            advanceCursor: false);
        await _markLegacyDone(uid, bikeId, scope);
      }
      legacyAfter = legacyPage.last.id;
      if (legacyPage.length < pageSize) break;
    }
    if ((await _readWatermark(scope)) == null) {
      // Nothing anywhere yet: record the swept-empty state (no cursor
      // invented — a null cursor always means full re-read).
      await _markLegacyDone(uid, bikeId, scope);
    }

    // Stamped sweep from the committed cursor, or cursorless for fresh
    // scopes (the legacy sweep above already consumed the null prefix, so
    // a plain head query is safe and needs no invented floor value).
    ServicePullCursor? cursor;
    final wm = await _readWatermark(scope);
    if (wm?.lastTsMillis != null && wm?.lastDocId != null) {
      cursor = ServicePullCursor(
        timestamp:
            DateTime.fromMillisecondsSinceEpoch(wm!.lastTsMillis!, isUtc: true),
        docId: wm.lastDocId!,
      );
    }
    while (true) {
      if (_currentUid() != uid) return;
      final page = await _page(
        uid: uid,
        bikeId: bikeId,
        limit: pageSize,
        after: cursor,
      );
      if (page.isEmpty) return;
      // A null can only appear here if the collection head was raced by
      // a concurrent legacy write mid-run. Validate to tell a genuine
      // straggler (skipped; the next run's head-check collects it) from
      // a malformed document (aborts loudly via fromMap, never silently
      // converted into success).
      final stamped = <RemoteServiceDoc>[];
      for (final doc in page) {
        if (_remoteTs(doc) != null) {
          stamped.add(doc);
        } else {
          ServiceRecord.fromMap(doc.id, doc.data);
        }
      }
      if (stamped.isEmpty) return;
      await _commitPage(uid, bikeId, scope, stamped, advanceCursor: true);
      final last = stamped.last;
      cursor = ServicePullCursor(timestamp: _remoteTs(last)!, docId: last.id);
      if (page.length < pageSize) return;
    }
  }

  /// Marks the legacy phase done while preserving whatever stamped cursor
  /// already exists (possibly none). Observational only: every run
  /// head-checks for stragglers regardless, so this flag never gates reads.
  Future<void> _markLegacyDone(String uid, String bikeId, String scope) {
    return _readWatermark(scope).then(
      (wm) => _writeWatermark(
        scope: scope,
        ownerUid: uid,
        bikeId: bikeId,
        lastTsMillis: wm?.lastTsMillis,
        lastDocId: wm?.lastDocId,
        legacyDone: true,
      ),
    );
  }

  DateTime? _remoteTs(RemoteServiceDoc doc) {
    final raw = doc.data['updatedAt'];
    if (raw is Timestamp) return raw.toDate();
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  Future<SyncWatermark?> _readWatermark(String scope) {
    return (_db.select(
      _db.syncWatermarks,
    )..where((t) => t.scope.equals(scope))).getSingleOrNull();
  }

  Future<void> _writeWatermark({
    required String scope,
    required String ownerUid,
    required String bikeId,
    required int? lastTsMillis,
    required String? lastDocId,
    required bool legacyDone,
  }) {
    return _db
        .into(_db.syncWatermarks)
        .insertOnConflictUpdate(
          SyncWatermarksCompanion.insert(
            scope: scope,
            ownerUid: ownerUid,
            bikeId: bikeId,
            lastTsMillis: Value(lastTsMillis),
            lastDocId: Value(lastDocId),
            legacyDone: Value(legacyDone),
            updatedAt: DateTime.now(),
          ),
        );
  }

  /// Commits one fetched page AND — for stamped pages only — advances the
  /// watermark to the page's final cursor, in ONE transaction under
  /// runRiderWrite: local rows → conflict rows → watermark → metrics.
  /// Failure rolls everything back, watermark included. Legacy pages
  /// commit rows without touching the cursor (their progress is tracked
  /// by the drain loop, and the stamped cursor must survive them).
  Future<void> _commitPage(
    String uid,
    String bikeId,
    String scope,
    List<RemoteServiceDoc> page, {
    required bool advanceCursor,
  }) async {
    if (_currentUid() != uid) return;
    final now = DateTime.now();
    await _db.runRiderWrite(
      () => _db.transaction(() async {
        DateTime? lastTs;
        String? lastId;
        for (final doc in page) {
          // Malformed remote documents abort the page (and the run):
          // fromMap throws loudly rather than corrupting local state.
          final remote = ServiceRecord.fromMap(doc.id, doc.data);
          final remoteTs = _remoteTs(doc);
          final local = await (_db.select(
            _db.serviceRecords,
          )..where((t) => t.id.equals(doc.id))).getSingleOrNull();
          if (local == null) {
            await _insertCanonical(
              remote,
              bikeId: bikeId,
              authoritativeUpdatedAt: remoteTs,
              now: now,
            );
          } else {
            await _merge(local, remote, bikeId, remoteTs, now);
          }
          lastTs = remoteTs;
          lastId = doc.id;
        }
        // Watermark = last COMMITTED document of this page (stamped
        // pages only; see advanceCursor).
        if (advanceCursor) {
          await _writeWatermark(
            scope: scope,
            ownerUid: uid,
            bikeId: bikeId,
            lastTsMillis: lastTs?.millisecondsSinceEpoch,
            lastDocId: lastId,
            legacyDone: true,
          );
        }
        await _recomputeMetrics(uid);
      }),
    );
  }

  /// Merges one remote doc against its local row. All effects land in the
  /// surrounding transaction.
  Future<void> _merge(
    ServiceRecordRow local,
    ServiceRecord remote,
    String bikeId,
    DateTime? remoteTs,
    DateTime now,
  ) async {
    final localMillis = _lwwMillis(local.authoritativeUpdatedAt);
    final remoteMillis = _lwwMillis(remoteTs);
    final localPending = local.pendingSync;

    // Deterministic tie-break for equal timestamps with differing
    // content: lexicographically-greater canonical form wins, so every
    // device computes the same outcome from the same pair. Compared over
    // domain CONTENT only (id is equal by construction; bikeId is pull
    // context, not conflicting content), with date fields normalized to
    // UTC first.
    int order = remoteMillis.compareTo(localMillis);
    if (order == 0) {
      final remoteForm = jsonEncode(_tieForm(remote.toFirestore()));
      final localForm = jsonEncode(_tieForm(_rowToMap(local)));
      order = remoteForm.compareTo(localForm);
    }

    if (order <= 0) {
      // Local wins (or identical): canonical state untouched. Pending
      // rows keep their queue entries and will push in due course.
      return;
    }
    // Remote wins.
    if (localPending) {
      // Preserve the losing local edit BEFORE replacing it. Its pending
      // queue rows are deleted: the edit lives on visibly in
      // SyncConflicts, and pushing the stale content afterward would
      // corrupt convergence. Terminal (failed) rows are left alone.
      await _db
          .into(_db.syncConflicts)
          .insert(
            SyncConflictsCompanion.insert(
              entityType: 'service_record',
              entityId: local.id,
              loserPayload: jsonEncode(_rowToMap(local)),
              loserUpdatedAt: local.updatedAt,
              winnerUpdatedAt: Value(remoteTs),
              capturedAt: now,
              reason: serviceConflictReasonRemoteNewer,
            ),
            onConflict: DoNothing(
              target: [
                _db.syncConflicts.entityType,
                _db.syncConflicts.entityId,
              ],
            ),
          );
      await (_db.delete(_db.syncQueueEntries)..where(
            (t) =>
                t.entityType.equals('service_record') &
                t.entityId.equals(local.id) &
                t.syncStatus.equals('pending'),
          ))
          .go();
    }
    await _replaceCanonical(local.id, remote, bikeId, remoteTs);
  }

  Future<void> _insertCanonical(
    ServiceRecord remote, {
    required String bikeId,
    required DateTime? authoritativeUpdatedAt,
    required DateTime now,
  }) {
    return _db
        .into(_db.serviceRecords)
        .insert(
          ServiceRecordsCompanion.insert(
            id: remote.id,
            bikeId: bikeId,
            serviceType: remote.serviceType,
            odometerKm: remote.odometerKm,
            serviceDate: remote.serviceDate,
            costInr: Value(remote.costInr?.toDouble()),
            serviceNumber: Value(remote.serviceNumber),
            maintenanceItems: Value(List<dynamic>.from(remote.maintenanceItems)),
            workshop: Value(remote.workshop),
            notes: Value(remote.notes),
            isScheduledRepair: Value(remote.isScheduledRepair),
            updatedAt: now,
            pendingSync: const Value(false),
            authoritativeUpdatedAt: Value(authoritativeUpdatedAt),
          ),
        );
  }

  Future<void> _replaceCanonical(
    String id,
    ServiceRecord remote,
    String bikeId,
    DateTime? remoteAuthoritative,
  ) {
    return (_db.update(_db.serviceRecords)..where((t) => t.id.equals(id)))
        .write(
      ServiceRecordsCompanion(
        bikeId: Value(bikeId),
        serviceType: Value(remote.serviceType),
        odometerKm: Value(remote.odometerKm),
        serviceDate: Value(remote.serviceDate),
        costInr: Value(remote.costInr?.toDouble()),
        serviceNumber: Value(remote.serviceNumber),
        maintenanceItems: Value(List<dynamic>.from(remote.maintenanceItems)),
        workshop: Value(remote.workshop),
        notes: Value(remote.notes),
        isScheduledRepair: Value(remote.isScheduledRepair),
        pendingSync: const Value(false),
        authoritativeUpdatedAt: Value(remoteAuthoritative),
      ),
    );
  }

  /// Normalizes date fields of a canonical form to UTC ISO strings so
  /// tie-break comparison is zone-independent.
  Map<String, dynamic> _utcNormalized(Map<String, dynamic> form) {
    const dateKeys = {'serviceDate', 'authoritativeUpdatedAt'};
    final out = Map<String, dynamic>.from(form);
    for (final key in dateKeys) {
      final value = out[key];
      if (value is String) {
        final parsed = DateTime.tryParse(value);
        if (parsed != null) out[key] = parsed.toUtc().toIso8601String();
      }
    }
    return out;
  }

  /// Tie-break form: normalized canonical content without identity or
  /// attribution (id is equal by construction here; bikeId names where
  /// the row was read, not what conflicts).
  Map<String, dynamic> _tieForm(Map<String, dynamic> form) {
    final out = _utcNormalized(form);
    out.remove('id');
    out.remove('bikeId');
    return out;
  }

  Map<String, dynamic> _rowToMap(ServiceRecordRow row) => {
    'id': row.id,
    'bikeId': row.bikeId,
    'serviceType': row.serviceType,
    'odometerKm': row.odometerKm,
    'serviceDate': row.serviceDate.toIso8601String(),
    'costInr': row.costInr,
    'serviceNumber': row.serviceNumber,
    'maintenanceItems': List<String>.from(row.maintenanceItems),
    'workshop': row.workshop,
    'notes': row.notes,
    'isScheduledRepair': row.isScheduledRepair,
    'authoritativeUpdatedAt': row.authoritativeUpdatedAt?.toIso8601String(),
  };

  /// RiderMetrics derives from committed local rows. After each page,
  /// raise the services counter to at least the local row count
  /// (monotonic, never backward) and enqueue a push through the existing
  /// coalescing path so the server converges. No-op when already
  /// correct, so clean pulls enqueue nothing.
  Future<void> _recomputeMetrics(String ownerUid) async {
    final existing =
        await (_db.select(
          _db.riderMetrics,
        )..where((t) => t.ownerUid.equals(ownerUid))).getSingleOrNull();
    if (existing == null) return;
    final total =
        await (_db.selectOnly(_db.serviceRecords)
              ..addColumns([_db.serviceRecords.id.count()]))
            .map((r) => r.read(_db.serviceRecords.id.count()) ?? 0)
            .getSingle();
    if (existing.servicesLogged >= total) return;
    final now = DateTime.now();
    await _db
        .into(_db.riderMetrics)
        .insertOnConflictUpdate(
          RiderMetricsCompanion.insert(
            ownerUid: ownerUid,
            servicesLogged: Value(total),
            updatedAt: now,
          ),
        );
    await (_db.delete(_db.syncQueueEntries)..where(
          (t) =>
              t.ownerUid.equals(ownerUid) &
              t.entityType.equals('rider_metrics') &
              t.syncStatus.equals('pending'),
        ))
        .go();
    await _db
        .into(_db.syncQueueEntries)
        .insert(
          SyncQueueEntriesCompanion.insert(
            ownerUid: ownerUid,
            entityType: 'rider_metrics',
            entityId: ownerUid,
            parentPath: 'users/$ownerUid',
            operation: 'create',
            syncStatus: 'pending',
            createdAt: now,
          ),
        );
  }
}
