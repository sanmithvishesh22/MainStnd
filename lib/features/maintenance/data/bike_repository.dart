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

import '../../../core/firestore/timestamps.dart';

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

  factory Bike.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) {
      throw StateError(
        'Bike.fromFirestore called on a non-existent document',
      );
    }
    return Bike(
      bikeId: doc.id,
      vehicleId: data['vehicleId'] as String,
      currentOdometer: (data['currentOdometer'] as num).toInt(),
      registrationNumber: data['registrationNumber'] as String?,
      createdAt: asDateTime(data['createdAt']),
      purchaseDate: asDateTime(data['purchaseDate']),
      photoUrl: data['photoUrl'] as String?,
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
    });
    return ref.id;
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
