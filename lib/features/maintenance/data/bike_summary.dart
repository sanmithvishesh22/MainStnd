import 'package:cloud_firestore/cloud_firestore.dart';

/// **Placeholder.** Part 1 owns bike identity/CRUD and doesn't yet
/// have a canonical `Bike` domain model in code (checked: no `class
/// Bike` anywhere in lib/ as of Aug 2026). This is the minimal subset
/// of `users/{userId}/bikes/{bikeId}` that the maintenance feature
/// needs to compute reminders — [vehicleId], [purchaseDate], and
/// [currentOdometerKm] — not a general-purpose bike model.
///
/// **When Part 1 defines the real `Bike` model, this class should be
/// deleted** and the maintenance feature should depend on that one
/// instead, to avoid two slightly-different representations of the
/// same document drifting apart. Flagging clearly here so it doesn't
/// get load-bearing by accident.
class BikeSummary {
  const BikeSummary({
    required this.bikeId,
    required this.vehicleId,
    required this.purchaseDate,
    required this.currentOdometerKm,
  });

  final String bikeId;
  final String vehicleId;
  final DateTime purchaseDate;
  final int currentOdometerKm;

  factory BikeSummary.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    if (data == null) {
      throw StateError(
        'BikeSummary.fromFirestore called on a non-existent document',
      );
    }
    final purchaseRaw = data['purchaseDate'];
    return BikeSummary(
      bikeId: doc.id,
      vehicleId: data['vehicleId'] as String,
      currentOdometerKm: (data['currentOdometer'] as num).toInt(),
      purchaseDate: purchaseRaw is Timestamp
          ? purchaseRaw.toDate()
          : DateTime.now(),
    );
  }
}

/// Reads `users/{userId}/bikes/{bikeId}`.
///
/// Exists so that no presentation-layer file has to name
/// [FirebaseFirestore]: this query sat inline in
/// maintenance_providers.dart, which was the app's last Firebase import
/// outside `core/` and a `data/` repository (T-102, acceptance criterion
/// 4). Co-located with [BikeSummary] deliberately — both are placeholders
/// that get deleted together when Part 1 defines the real `Bike` model,
/// and one file is one `rm`.
class BikeSummaryRepository {
  BikeSummaryRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  /// Behaviour is unchanged from the inline version it replaced: a missing
  /// bike document still surfaces as [BikeSummary.fromFirestore]'s
  /// StateError inside the stream rather than a typed MaintenanceFailure.
  /// Left that way on purpose — this step moved a query, it did not
  /// change error semantics, and tightening it belongs with the Part 1
  /// Bike model that replaces both of these classes.
  Stream<BikeSummary> watch({required String userId, required String bikeId}) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('bikes')
        .doc(bikeId)
        .snapshots()
        .map(BikeSummary.fromFirestore);
  }
}
