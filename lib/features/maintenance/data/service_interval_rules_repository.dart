// T-102 -- repointed from Firestore at the local database.
//
// Rules.md Section 3: every screen reads SQLite, no screen reads Firestore.
// The rules still originate in Firestore, but core/sync hydrates them into
// this table once per launch and this repository sits downstream of that. The
// signature and both typed failures are unchanged, so the reminder calculator
// and every caller are untouched by the move.

import '../../../core/database/app_database.dart';
import '../domain/maintenance_failure.dart';
import '../domain/models/service_interval_rule.dart';

/// Reads the local `service_interval_rules` table. This should be the only
/// place in the app that reads it.
class ServiceIntervalRulesRepository {
  ServiceIntervalRulesRepository(this._db);

  final AppDatabase _db;

  /// Throws [MaintenanceFailure.noServiceRulesForVehicle] if no row exists for
  /// [vehicleId]. That is an expected, UI-relevant case -- the vehicle is not
  /// in the catalogue yet, or reference data has not hydrated yet -- rather
  /// than an exceptional one, so it stays a typed failure instead of a null
  /// return that is easy to forget to check.
  Future<ServiceIntervalRule> fetch(String vehicleId) async {
    try {
      final ServiceIntervalRuleRow? row =
          await (_db.select(_db.serviceIntervalRules)
                ..where((t) => t.vehicleId.equals(vehicleId)))
              .getSingleOrNull();
      if (row == null) {
        throw MaintenanceFailure.noServiceRulesForVehicle(vehicleId);
      }

      // The JSON converter has already decoded serviceSchedule, so this hands
      // fromMap the same shape Firestore used to. Deliberately not a separate
      // fromRow constructor: one parse path means the ascending sort and the
      // nested maintenanceItems parsing cannot drift between two sources.
      //
      // T-112: `source` and `lastVerified` were on the row all along — T-101
      // put both columns in as NOT NULL rather than deferring them — and this
      // map was the single place on the path that dropped them.
      return ServiceIntervalRule.fromMap(vehicleId, <String, dynamic>{
        'costTier': row.costTier,
        'serviceSchedule': row.serviceSchedule,
        'source': row.source,
        'lastVerified': row.lastVerified,
      });
    } on MaintenanceFailure {
      rethrow;
    } catch (e) {
      throw MaintenanceFailure.unknown(e);
    }
  }
}
