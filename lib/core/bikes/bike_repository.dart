// The real Bike model and its Firestore repository, replacing BikeSummary.
//
// BikeSummary was an explicit temporary placeholder (its own doc comment said
// "delete when Part 1 defines the real Bike model"). This is that model.
// Bike carries every field firestore.rules allows on a bike document, with the
// two that Add Bike does not initially write (purchaseDate, photoUrl) nullable.
//
// Like BikeSummaryRepository before it, this file keeps all Firestore access
// out of providers and screens (T-102, acceptance criterion 4).

import 'package:cloud_firestore/cloud_firestore.dart';

import '../firestore/timestamps.dart';

/// Lifecycle state of a bike (T-304 D6).
///
/// The enum value names are the canonical Firestore representation
/// (`BikeStatus.sold.name == 'sold'`), so there is no mapping table to
/// drift from the rules allowlist. `status` is lifecycle state only --
/// the UI-selected bike remains `defaultBikeId` on the user profile.
enum BikeStatus {
  active,
  sold,
}

/// A `users/{userId}/bikes/{bikeId}` Firestore document.
class Bike {
  const Bike({
    required this.bikeId,
    required this.vehicleId,
    required this.currentOdometer,
    this.registrationNumber,
    this.createdAt,
    this.purchaseDate,
    this.photoUrl,
    this.status = BikeStatus.active,
  });

  final String bikeId;

  /// The resolved vehicle catalog id from T-104. Immutable after creation
  /// (enforced by firestore.rules).
  final String vehicleId;

  /// Odometer reading in km at time of creation (or latest update).
  final int currentOdometer;

  /// Registration plate number, e.g. "KA02LN1123".
  final String? registrationNumber;

  /// Server timestamp set on creation. Null only during the brief
  /// optimistic-write window (which this app does not have, because
  /// Firestore persistence is disabled -- see firestore_config.dart).
  final DateTime? createdAt;

  /// Not collected during Add Bike (D18). Nullable because it is absent
  /// on every bike created through that flow.
  final DateTime? purchaseDate;

  /// Not collected during Add Bike (D18).
  final String? photoUrl;

  /// Lifecycle state (T-304 D6). Non-nullable in the model: documents
  /// written before `status` existed read back as [BikeStatus.active].
  final BikeStatus status;

  factory Bike.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) {
      throw StateError(
        'Bike.fromFirestore called on a non-existent document',
      );
    }
    final rawStatus = data['status'] as String?;
    final BikeStatus status;
    if (rawStatus == null) {
      // Pre-T-304-Slice-4 documents carry no status; they were fully
      // usable bikes, so they read as active rather than failing.
      status = BikeStatus.active;
    } else if (rawStatus == BikeStatus.sold.name) {
      status = BikeStatus.sold;
    } else if (rawStatus == BikeStatus.active.name) {
      status = BikeStatus.active;
    } else {
      throw StateError('Bike.fromFirestore: unknown status "$rawStatus"');
    }
    return Bike(
      bikeId: doc.id,
      vehicleId: data['vehicleId'] as String,
      currentOdometer: (data['currentOdometer'] as num).toInt(),
      registrationNumber: data['registrationNumber'] as String?,
      createdAt: asDateTime(data['createdAt']),
      purchaseDate: asDateTime(data['purchaseDate']),
      photoUrl: data['photoUrl'] as String?,
      status: status,
    );
  }
}

/// Reads and writes `users/{userId}/bikes/`.
class BikeRepository {
  BikeRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _collection(String uid) {
    return _firestore.collection('users').doc(uid).collection('bikes');
  }

  /// Creates a bike document with a Firestore-generated bikeId and returns
  /// the generated id.
  ///
  /// Uses `collection.doc()` for id generation then `ref.set()` -- never
  /// `.add()` -- so the bikeId is known before the write and can be used
  /// for the defaultBikeId update that follows.
  Future<String> create({
    required String uid,
    required String vehicleId,
    required int currentOdometer,
    required String registrationNumber,
  }) async {
    final ref = _collection(uid).doc();
    await ref.set({
      'vehicleId': vehicleId,
      'currentOdometer': currentOdometer,
      'registrationNumber': registrationNumber,
      'createdAt': FieldValue.serverTimestamp(),
      // New bikes are always active (T-304 D6).
      'status': BikeStatus.active.name,
    });
    return ref.id;
  }

  /// Marks a bike sold (T-304 D6–D9).
  ///
  /// Updates only the `status` field. No fill-up, service record, ride, or
  /// other historical document is touched (D10: no cascade). Ownership is
  /// enforced by `firestore.rules` (owner-only update). Idempotent:
  /// marking an already-sold bike sold is a no-op write with no side
  /// effects. Direct Firestore write, online-only -- D3 keeps offline
  /// bike operations out of scope.
  Future<void> markSold({required String uid, required String bikeId}) {
    return _collection(uid).doc(bikeId).update({
      'status': BikeStatus.sold.name,
    });
  }

  /// All bikes for a user. The stream fires on any change to the collection.
  Stream<List<Bike>> watchAll(String uid) {
    return _collection(uid)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(Bike.fromFirestore).toList());
  }

  /// A single bike document.
  Stream<Bike> watch({required String uid, required String bikeId}) {
    return _collection(uid)
        .doc(bikeId)
        .snapshots()
        .map(Bike.fromFirestore);
  }
}
