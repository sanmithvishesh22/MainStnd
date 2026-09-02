import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/maintenance_failure.dart';
import '../domain/models/service_record.dart';

/// Reads/writes `users/{userId}/bikes/{bikeId}/serviceRecords/{recordId}`.
/// Owner-only per firestore.rules — no allowlist restriction on
/// fields beyond serviceType/odometerKm/costInr being validated when
/// present.
class ServiceRecordsRepository {
  ServiceRecordsRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _collection(
    String userId,
    String bikeId,
  ) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('bikes')
        .doc(bikeId)
        .collection('serviceRecords');
  }

  /// The snapshot-to-model step, kept in the layer that is allowed to know
  /// what a snapshot is. ServiceRecord itself now takes a plain map, so
  /// the tear-off has to live here rather than on the model.
  static ServiceRecord _toRecord(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) => ServiceRecord.fromMap(doc.id, doc.data());

  /// Live stream, ordered newest-first — reminders logic (see
  /// ReminderCalculator) doesn't actually care about order since it
  /// reduces over the whole list, but UI screens showing service
  /// history will want this ordering already applied.
  Stream<List<ServiceRecord>> watch({
    required String userId,
    required String bikeId,
  }) {
    return _collection(userId, bikeId)
        .orderBy('serviceDate', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(_toRecord).toList());
  }

  Future<List<ServiceRecord>> fetch({
    required String userId,
    required String bikeId,
  }) async {
    try {
      final snapshot = await _collection(userId, bikeId).get();
      return snapshot.docs.map(_toRecord).toList();
    } catch (e) {
      throw MaintenanceFailure.unknown(e);
    }
  }

  Future<void> add({
    required String userId,
    required String bikeId,
    required ServiceRecord record,
  }) async {
    try {
      await _collection(userId, bikeId).add(record.toFirestore());
    } catch (e) {
      throw MaintenanceFailure.unknown(e);
    }
  }
}
