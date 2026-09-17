// T-301 Slice 3 — Firestore fill-up page reader (direct reads, D301-B7).
//
// Lives in fuel/data (not core/sync) because only this feature may name the
// FillUp collection layout; Firebase imports stay inside data/ repositories
// per Architecture.md §9. The coordinator consumes it through the
// [FillUpPageQuery] seam so tests inject fakes without Firestore.

import 'package:cloud_firestore/cloud_firestore.dart';

/// One remote document: Firestore id + raw field map.
class RemoteFillUpDoc {
  const RemoteFillUpDoc({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;
}

/// Resume cursor: authoritative timestamp + document id. The production
/// source passes the id as a plain string: the native SDK resolves it
/// against the queried collection (a DocumentReference OBJECT crashes the
/// MethodChannel codec, and an empty id is not a valid path segment — so
/// coordinators emit real ids, using '~' for the fresh-start floor).
/// Fakes compare fields directly.
class PullCursor {
  const PullCursor({required this.timestamp, required this.docId});

  final DateTime timestamp;
  final String docId;
}

/// Deterministic page query for one bike.
///
/// Two shapes, one ordering root:
/// - legacy sweep ([legacyOnly]=true): `updatedAt == null` filter ordered
///   by document id, resumed with [legacyAfterId] (plain id string; the
///   source translates it for the SDK). Finds pre-cutover docs that plain
///   ordered queries exclude.
/// - stamped sweep: ascending (updatedAt, document id), resumed after
///   [after]. Null timestamps are excluded here by construction (callers
///   only resume from real stamped cursors).
/// [limit] bounds the page; callers must not assume coverage.
typedef FillUpPageQuery = Future<List<RemoteFillUpDoc>> Function({
  required String uid,
  required String bikeId,
  required int limit,
  PullCursor? after,
  bool legacyOnly,
  String? legacyAfterId,
});

/// Production query (D301-4: parent-scoped, per bike).
///
/// Two shapes share one ordering root:
/// - legacy sweep ([legacyOnly]=true): `updatedAt == null` filter with
///   `__name__` ordering and optional docId-string resume cursor;
/// - stamped sweep: plain (updatedAt, `__name__`) ordering with an
///   optional [PullCursor].
/// Reads fail closed on error (pull aborts, watermark untouched).
Future<List<RemoteFillUpDoc>> firestoreFillUpPage({
  required String uid,
  required String bikeId,
  required int limit,
  PullCursor? after,
  bool legacyOnly = false,
  String? legacyAfterId,
  FirebaseFirestore? firestore,
}) async {
  final db = firestore ?? FirebaseFirestore.instance;
  final collection = db
      .collection('users')
      .doc(uid)
      .collection('bikes')
      .doc(bikeId)
      .collection('fillUps');
  if (legacyOnly) {
    // Legacy sweep: null-timestamp docs are invisible to BOTH ordered
    // queries (orderBy omits field-missing docs) and isNull filters
    // (which match only explicit nulls) — both measured in production.
    // Id-ordering alone includes every document deterministically, so
    // the sweep pages by docId and the coordinator keeps only the
    // missing-timestamp ones.
    var legacy = collection.orderBy(FieldPath.documentId);
    if (legacyAfterId != null) {
      legacy = legacy.startAfter([legacyAfterId]);
    }
    final snapshot = await legacy.limit(limit).get();
    return snapshot.docs
        .map((d) => RemoteFillUpDoc(id: d.id, data: d.data()))
        .toList();
  }
  var query = collection
      .orderBy('updatedAt')
      .orderBy(FieldPath.documentId);
  if (after != null) {
    query = query.startAfter([
      Timestamp.fromDate(after.timestamp),
      after.docId,
    ]);
  }
  final snapshot = await query.limit(limit).get();
  return snapshot.docs
      .map((d) => RemoteFillUpDoc(id: d.id, data: d.data()))
      .toList();
}
