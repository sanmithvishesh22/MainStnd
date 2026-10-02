// T-305 — Firestore service-record page reader (direct reads).
//
// Lives in maintenance/data (not core/sync) because only this feature may
// name the ServiceRecords collection layout; Firebase imports stay inside
// data/ repositories per Architecture.md §9. The coordinator consumes it
// through the [ServicePageQuery] seam so tests inject fakes without
// Firestore. Mirrors fill_up_pull_source.dart deliberately: same two
// shapes, same ordering root, same cursor rules.

import 'package:cloud_firestore/cloud_firestore.dart';

/// One remote document: Firestore id + raw field map.
class RemoteServiceDoc {
  const RemoteServiceDoc({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;
}

/// Resume cursor: authoritative timestamp + document id. Same rules as
/// the fill-up pull cursor: the production source passes the id as a
/// plain string, fakes compare fields directly.
class ServicePullCursor {
  const ServicePullCursor({required this.timestamp, required this.docId});

  final DateTime timestamp;
  final String docId;
}

/// Deterministic page query for one bike.
///
/// Two shapes, one ordering root:
/// - legacy sweep ([legacyOnly]=true): `updatedAt == null` filter ordered
///   by document id, resumed with [legacyAfterId]. Finds docs that plain
///   ordered queries exclude (e.g. records written directly before the
///   T-305 queue path stamped them).
/// - stamped sweep: ascending (updatedAt, document id), resumed after
///   [after]. Null timestamps are excluded here by construction (callers
///   only resume from real stamped cursors).
/// [limit] bounds the page; callers must not assume coverage.
typedef ServicePageQuery = Future<List<RemoteServiceDoc>> Function({
  required String uid,
  required String bikeId,
  required int limit,
  ServicePullCursor? after,
  bool legacyOnly,
  String? legacyAfterId,
});

/// Production query: parent-scoped, per bike. Reads fail closed on error
/// (pull aborts, watermark untouched).
Future<List<RemoteServiceDoc>> firestoreServicePage({
  required String uid,
  required String bikeId,
  required int limit,
  ServicePullCursor? after,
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
      .collection('serviceRecords');
  if (legacyOnly) {
    // Id-ordering alone includes every document deterministically, so
    // the sweep pages by docId and the coordinator keeps only the
    // missing-timestamp ones.
    var legacy = collection.orderBy(FieldPath.documentId);
    if (legacyAfterId != null) {
      legacy = legacy.startAfter([legacyAfterId]);
    }
    final snapshot = await legacy.limit(limit).get();
    return snapshot.docs
        .map((d) => RemoteServiceDoc(id: d.id, data: d.data()))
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
      .map((d) => RemoteServiceDoc(id: d.id, data: d.data()))
      .toList();
}
