// T-311 — Firestore document page reader (direct reads).
//
// Lives in maintenance/data because only this feature may name the
// documents collection layout. The coordinator consumes it through the
// [DocumentPageQuery] seam so tests inject fakes without Firestore.
// Mirrors service_pull_source.dart deliberately: same two shapes, same
// ordering root, same cursor rules.

import 'package:cloud_firestore/cloud_firestore.dart';

/// One remote document: Firestore id + raw field map.
class RemoteDocumentDoc {
  const RemoteDocumentDoc({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;
}

/// Resume cursor: authoritative timestamp + document id. Same rules as
/// the sibling pull cursors: the production source passes the id as a
/// plain string, fakes compare fields directly.
class DocumentPullCursor {
  const DocumentPullCursor({required this.timestamp, required this.docId});

  final DateTime timestamp;
  final String docId;
}

/// Deterministic page query for one bike.
///
/// Two shapes, one ordering root:
/// - legacy sweep ([legacyOnly]=true): `updatedAt == null` filter ordered
///   by document id, resumed with [legacyAfterId].
/// - stamped sweep: ascending (updatedAt, document id), resumed after
///   [after]. Null timestamps are excluded here by construction.
/// [limit] bounds the page; callers must not assume coverage.
typedef DocumentPageQuery = Future<List<RemoteDocumentDoc>> Function({
  required String uid,
  required String bikeId,
  required int limit,
  DocumentPullCursor? after,
  bool legacyOnly,
  String? legacyAfterId,
});

/// Production query: parent-scoped, per bike. Reads fail closed on error
/// (pull aborts, watermark untouched).
Future<List<RemoteDocumentDoc>> firestoreDocumentPage({
  required String uid,
  required String bikeId,
  required int limit,
  DocumentPullCursor? after,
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
      .collection('documents');
  if (legacyOnly) {
    var legacy = collection.orderBy(FieldPath.documentId);
    if (legacyAfterId != null) {
      legacy = legacy.startAfter([legacyAfterId]);
    }
    final snapshot = await legacy.limit(limit).get();
    return snapshot.docs
        .map((d) => RemoteDocumentDoc(id: d.id, data: d.data()))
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
      .map((d) => RemoteDocumentDoc(id: d.id, data: d.data()))
      .toList();
}
