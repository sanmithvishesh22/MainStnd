import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/maintenance_failure.dart';
import '../domain/models/service_interval_rule.dart';

/// Reads `serviceIntervalRules/{vehicleId}` — server-authoritative,
/// read-only for clients (see firestore.rules: `allow write: if
/// false` on this collection). This should be the only place in the
/// app that reads this collection directly.
class ServiceIntervalRulesRepository {
  ServiceIntervalRulesRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  /// Throws [MaintenanceFailure.noServiceRulesForVehicle] if no
  /// document exists for [vehicleId] — this is an expected,
  /// UI-relevant case (vehicle not yet in the catalog), not an
  /// exceptional one, so it's a typed failure rather than a null
  /// return that's easy to forget to check.
  Future<ServiceIntervalRule> fetch(String vehicleId) async {
    try {
      final doc = await _firestore
          .collection('serviceIntervalRules')
          .doc(vehicleId)
          .get();
      final data = doc.data();
      if (data == null) {
        throw MaintenanceFailure.noServiceRulesForVehicle(vehicleId);
      }
      return ServiceIntervalRule.fromMap(vehicleId, data);
    } on MaintenanceFailure {
      rethrow;
    } catch (e) {
      throw MaintenanceFailure.unknown(e);
    }
  }
}
