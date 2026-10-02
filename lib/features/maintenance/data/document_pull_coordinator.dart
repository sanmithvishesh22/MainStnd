// T-311 — incremental document pull.
//
// Pulls users/{uid}/bikes/{bikeId}/documents per bike, commits each
// page locally BEFORE advancing that bike's watermark, and preserves
// losing local pending edits in SyncConflicts. Reads Firestore directly;
// the backend is the outbound write authority only.
//
// Ports ServicePullCoordinator deliberately: same safety properties —
// watermark = last COMMITTED cursor; absence from a pull NEVER deletes
// local rows; legacy (null-timestamp) docs compare as epoch; equal
// authoritative timestamps resolve by deterministic content order;
// single-flight per uid; UID re-checked before every commit; sign-out
// wipe serializes through the same runRiderWrite mutex. No metrics
// recompute: T-311 defines no counter.

// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/models/vehicle_document.dart';
import 'document_pull_source.dart';

/// Bounded page size: a bike holds a handful of documents; one page
/// almost always covers them.
const documentPullPageSize = 100;

/// Conflict reason stored on every preserved loser. Fixed string, never
/// parsed back into behavior.
const documentConflictReasonRemoteNewer = 'remote-newer';

/// Scope identity for a bike's document watermark. Deterministic:
/// collection + owner + bike, so cursors can never cross bikes.
String documentPullScope(String uid, String bikeId) =>
    'documents/$uid/$bikeId';

/// Last-write-wins comparison key: authoritative millis, or epoch (0)
/// for legacy nulls on either side.
int _lwwMillis(DateTime? authoritative) =>
    authoritative?.millisecondsSinceEpoch ?? 0;

class DocumentPullCoordinator {
  DocumentPullCoordinator({
    required AppDatabase db,
    required DocumentPageQuery pullPage,
    required Future<List<String>> Function(String uid) listBikeIds,
    required String? Function() currentUid,
    this.pageSize = documentPullPageSize,
    this.queryTimeout = const Duration(seconds: 15),
  }) : _db = db,
       _pullPage = pullPage,
       _listBikeIds = listBikeIds,
       _currentUid = currentUid;

  final AppDatabase _db;
  final DocumentPageQuery _pullPage;
  final Future<List<String>> Function(String uid) _listBikeIds;
  final String? Function() _currentUid;
  final int pageSize;
  final Duration queryTimeout;

  /// One in-flight pull per uid (same keyed-Future pattern as the push
  /// processor's D5 single-flight).
  final Map<String, Future<void>> _inFlight = <String, Future<void>>{};

  Future<void> pullForUid(String uid) {
    return _inFlight[uid] ??= _run(uid).whenComplete(() {
      _inFlight.remove(uid);
    });
  }

  /// Pulls one bike's documents. Public for the restore orchestrator,
  /// which sequences bikes itself for progress; not single-flighted
  /// here — the caller serializes.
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

  Future<List<RemoteDocumentDoc>> _page({
    required String uid,
    required String bikeId,
    required int limit,
    DocumentPullCursor? after,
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
    final scope = documentPullScope(uid, bikeId);

    // Legacy sweep on EVERY run: id-ordered pages find docs that plain
    // ordered queries exclude. Only missing-timestamp docs commit here.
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
      await _markLegacyDone(uid, bikeId, scope);
    }

    // Stamped sweep from the committed cursor, or cursorless for fresh
    // scopes.
    DocumentPullCursor? cursor;
    final wm = await _readWatermark(scope);
    if (wm?.lastTsMillis != null && wm?.lastDocId != null) {
      cursor = DocumentPullCursor(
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
      final stamped = <RemoteDocumentDoc>[];
      for (final doc in page) {
        if (_remoteTs(doc) != null) {
          stamped.add(doc);
        } else {
          VehicleDocument.fromMap(doc.id, doc.data);
        }
      }
      if (stamped.isEmpty) return;
      await _commitPage(uid, bikeId, scope, stamped, advanceCursor: true);
      final last = stamped.last;
      cursor = DocumentPullCursor(timestamp: _remoteTs(last)!, docId: last.id);
      if (page.length < pageSize) return;
    }
  }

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

  DateTime? _remoteTs(RemoteDocumentDoc doc) {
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

  Future<void> _commitPage(
    String uid,
    String bikeId,
    String scope,
    List<RemoteDocumentDoc> page, {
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
          final remote = VehicleDocument.fromMap(doc.id, doc.data);
          final remoteTs = _remoteTs(doc);
          final local = await (_db.select(
            _db.riderDocuments,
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
      }),
    );
  }

  Future<void> _merge(
    DocumentRow local,
    VehicleDocument remote,
    String bikeId,
    DateTime? remoteTs,
    DateTime now,
  ) async {
    final localMillis = _lwwMillis(local.authoritativeUpdatedAt);
    final remoteMillis = _lwwMillis(remoteTs);
    final localPending = local.pendingSync;

    int order = remoteMillis.compareTo(localMillis);
    if (order == 0) {
      final remoteForm = jsonEncode(_tieForm(remote.toFirestore()));
      final localForm = jsonEncode(_tieForm(_rowToMap(local)));
      order = remoteForm.compareTo(localForm);
    }

    if (order <= 0) {
      return;
    }
    if (localPending) {
      await _db
          .into(_db.syncConflicts)
          .insert(
            SyncConflictsCompanion.insert(
              entityType: 'document',
              entityId: local.id,
              loserPayload: jsonEncode(_rowToMap(local)),
              loserUpdatedAt: local.updatedAt,
              winnerUpdatedAt: Value(remoteTs),
              capturedAt: now,
              reason: documentConflictReasonRemoteNewer,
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
                t.entityType.equals('document') &
                t.entityId.equals(local.id) &
                t.syncStatus.equals('pending'),
          ))
          .go();
    }
    await _replaceCanonical(local.id, remote, bikeId, remoteTs);
  }

  Future<void> _insertCanonical(
    VehicleDocument remote, {
    required String bikeId,
    required DateTime? authoritativeUpdatedAt,
    required DateTime now,
  }) {
    return _db
        .into(_db.riderDocuments)
        .insert(
          RiderDocumentsCompanion.insert(
            id: remote.id,
            bikeId: bikeId,
            docType: remote.type.slug,
            docNumber: remote.number,
            issueDate: remote.issueDate,
            expiryDate: remote.expiryDate,
            claimNumber: Value(remote.claimNumber),
            issuer: Value(remote.issuer),
            photoUrls: Value(List<dynamic>.from(remote.photoUrls)),
            updatedAt: now,
            pendingSync: const Value(false),
            authoritativeUpdatedAt: Value(authoritativeUpdatedAt),
          ),
        );
  }

  Future<void> _replaceCanonical(
    String id,
    VehicleDocument remote,
    String bikeId,
    DateTime? remoteAuthoritative,
  ) {
    return (_db.update(_db.riderDocuments)..where((t) => t.id.equals(id)))
        .write(
      RiderDocumentsCompanion(
        bikeId: Value(bikeId),
        docType: Value(remote.type.slug),
        docNumber: Value(remote.number),
        issueDate: Value(remote.issueDate),
        expiryDate: Value(remote.expiryDate),
        claimNumber: Value(remote.claimNumber),
        issuer: Value(remote.issuer),
        photoUrls: Value(List<dynamic>.from(remote.photoUrls)),
        pendingSync: const Value(false),
        authoritativeUpdatedAt: Value(remoteAuthoritative),
      ),
    );
  }

  Map<String, dynamic> _utcNormalized(Map<String, dynamic> form) {
    const dateKeys = {'issueDate', 'expiryDate', 'authoritativeUpdatedAt'};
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

  Map<String, dynamic> _tieForm(Map<String, dynamic> form) {
    final out = _utcNormalized(form);
    out.remove('id');
    out.remove('bikeId');
    return out;
  }

  Map<String, dynamic> _rowToMap(DocumentRow row) => {
    'id': row.id,
    'bikeId': row.bikeId,
    'docType': row.docType,
    'docNumber': row.docNumber,
    'issueDate': row.issueDate.toIso8601String(),
    'expiryDate': row.expiryDate.toIso8601String(),
    'claimNumber': row.claimNumber,
    'issuer': row.issuer,
    'photoUrls': List<String>.from(row.photoUrls),
    'authoritativeUpdatedAt': row.authoritativeUpdatedAt?.toIso8601String(),
  };
}
