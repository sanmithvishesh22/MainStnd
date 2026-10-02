// T-306 — warranty rule lookup and coverage validation.
//
// Reads the hydrated WarrantyRules table (T-102) joined against the
// Vehicles catalog by the single locked convention: a warranty document
// id is [brandSlug] of its brand, derived from the vehicle document —
// never stored separately, never guessed. Every miss throws a typed
// [WarrantyRuleFailure] naming both identifiers instead of returning a
// silent nothing; that loudness is the entire point of this ticket.

import '../../../core/database/app_database.dart';
import '../domain/maintenance_failure.dart';
import '../domain/models/warranty_rule.dart';

class WarrantyRulesRepository {
  WarrantyRulesRepository(this._db);

  final AppDatabase _db;

  /// The warranty rule for a brand slug (`ktm`), or null when the
  /// catalog holds no such rule. Plain read — absence here is data,
  /// not an error; [fetchForVehicleId] decides what absence means.
  Future<WarrantyRule?> fetchByBrandId(String brandId) async {
    try {
      final row = await (_db.select(_db.warrantyRules)
            ..where((t) => t.brandId.equals(brandId)))
          .getSingleOrNull();
      if (row == null) return null;
      return _toDomain(row);
    } on WarrantyRuleFailure {
      rethrow;
    } catch (e) {
      throw MaintenanceFailure.unknown(e);
    }
  }

  /// The warranty rule covering [vehicleId], resolved
  /// vehicle → brand → slug → rule. Throws [WarrantyRuleFailure]
  /// naming both identifiers when the vehicle is unknown to the
  /// catalog or its brand has no rule — never a silent null. T-308
  /// maps these throws to its explicit unknown state.
  Future<WarrantyRule> fetchForVehicleId(String vehicleId) async {
    final vehicle = await _vehicleBrand(vehicleId);
    if (vehicle == null) {
      throw WarrantyRuleFailure(
        code: 'warranty-vehicle-unknown',
        message: 'We could not load the warranty information for this bike.',
        ruleId: vehicleId,
        expected: 'catalogued vehicle',
      );
    }
    final slug = brandSlug(vehicle);
    final rule = await fetchByBrandId(slug);
    if (rule == null) {
      throw WarrantyRuleFailure(
        code: 'warranty-brand-uncovered',
        message: 'We could not load the warranty information for this bike.',
        ruleId: vehicleId,
        expected: slug,
      );
    }
    return rule;
  }

  /// Validates every stored warranty rule against the catalog. Throws
  /// [WarrantyRuleFailure] naming both identifiers when a rule's
  /// document id is not the slug of its brand, or when a rule's brand
  /// matches no catalogued vehicle. Returns the validated rule count.
  Future<int> validateCoverage() async {
    final rules = await _db.select(_db.warrantyRules).get();
    final brands = (await (_db.selectOnly(_db.vehicles)
          ..addColumns([_db.vehicles.brand]))
        .map((r) => r.read(_db.vehicles.brand))
        .get()).toSet();
    for (final row in rules) {
      final expectedSlug = brandSlug(row.brand);
      if (row.brandId != expectedSlug) {
        throw WarrantyRuleFailure(
          code: 'warranty-id-mismatch',
          message: 'Warranty reference data failed validation.',
          ruleId: row.brandId,
          expected: expectedSlug,
        );
      }
      if (!brands.contains(row.brand)) {
        throw WarrantyRuleFailure(
          code: 'warranty-brand-dangling',
          message: 'Warranty reference data failed validation.',
          ruleId: row.brandId,
          expected: row.brand,
        );
      }
    }
    return rules.length;
  }

  Future<String?> _vehicleBrand(String vehicleId) async {
    try {
      final row = await (_db.select(_db.vehicles)
            ..where((t) => t.vehicleId.equals(vehicleId)))
          .getSingleOrNull();
      return row?.brand;
    } on WarrantyRuleFailure {
      rethrow;
    } catch (e) {
      throw MaintenanceFailure.unknown(e);
    }
  }

  WarrantyRule _toDomain(WarrantyRuleRow row) {
    try {
      return WarrantyRule.fromMap(row.brandId, {
        'brand': row.brand,
        'warrantyPeriodMonths': row.warrantyPeriodMonths,
        'warrantyPeriodKm': row.warrantyPeriodKm,
        'paidServiceWindowDays': row.paidServiceWindowDays,
        'disclaimerNote': row.disclaimerNote,
        'conditions': row.conditions,
        'source': row.source,
        'lastVerified': row.lastVerified,
      });
    } on FormatException catch (e) {
      throw WarrantyRuleFailure(
        code: 'warranty-malformed-rule',
        message: 'Warranty reference data failed validation.',
        ruleId: row.brandId,
        expected: e.message,
      );
    }
  }
}
