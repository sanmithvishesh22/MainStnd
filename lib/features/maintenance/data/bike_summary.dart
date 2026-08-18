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

  factory BikeSummary.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) {
      throw StateError('BikeSummary.fromFirestore called on a non-existent document');
    }
    final purchaseRaw = data['purchaseDate'];
    return BikeSummary(
      bikeId: doc.id,
      vehicleId: data['vehicleId'] as String,
      currentOdometerKm: (data['currentOdometer'] as num).toInt(),
      purchaseDate: purchaseRaw is Timestamp ? purchaseRaw.toDate() : DateTime.now(),
    );
  }
}
