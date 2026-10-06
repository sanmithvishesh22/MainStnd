// T-104 -- the only reader of the local `vehicles` table.
//
// Mirrors ServiceIntervalRulesRepository: takes the AppDatabase, reads one
// table, maps rows into a domain type, and wraps anything unexpected in a
// typed MaintenanceFailure. Rules.md Section 3 -- every screen reads SQLite.
//
// The mapping is where the domain stops being able to see the catalog. Only
// the seven fields VehicleCandidate declares survive it; `lastVerified`,
// `generation`, `status`, `verificationStatus` and `source` are dropped here,
// which is what makes Section 8's "never resolve by lastVerified" structural.

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/maintenance_failure.dart';
import '../domain/models/vehicle_candidate.dart';
import '../domain/vehicle_resolver.dart';

/// Reads candidate vehicles out of the local catalog.
class VehiclesRepository {
  VehiclesRepository(this._db);

  final AppDatabase _db;

  /// Every catalog row for [brand] and [model], at every year and every
  /// variant.
  ///
  /// [model] is matched by [sameModelName] -- the same tokens in any order,
  /// or the same characters ignoring whitespace -- so the rule holds on the
  /// way out of the database as well as inside the resolver. Narrowing the model in SQL would have decided it here instead,
  /// and decided it wrongly.
  ///
  /// Deliberately unfiltered beyond brand and model: Section 2 decides whether
  /// a requested variant exists by looking across all years, and Section 6
  /// builds its displacement groups from the applicable set, so both need the
  /// whole brand-and-model slice rather than a pre-narrowed one.
  ///
  /// Returns an empty list when the catalog carries no such brand or model,
  /// which the resolver reads as unresolved rather than as a failure.
  Future<List<VehicleCandidate>> candidatesFor({
    required String brand,
    required String model,
  }) async {
    // ponytail: SQLite's lower() is ASCII-only, which is fine for a catalog of
    // Indian brand and model names. Swap in a collation if a non-ASCII brand
    // ever lands. Matching is case-insensitive on the query side only -- a
    // catalog value stored with stray whitespace is a data defect, and missing
    // it yields unresolved rather than a wrong match.
    final String wantedBrand = brand.trim().toLowerCase();
    try {
      // Brand narrows in SQL. The model cannot: token-order insensitivity
      // needs the tokens sorted, and SQLite has no expression for that, so the
      // brand's slice is read and the model matched in Dart.
      // ponytail: that slice is every model the brand carries. A generated
      // sorted-token column with an index would be the fix if a brand's
      // catalog ever grows enough for this to show up in a trace.
      final List<VehicleRow> rows =
          await (_db.select(_db.vehicles)..where(
                (Vehicles t) => t.brand.lower().equals(wantedBrand),
              ))
              .get();
      return rows
          .where((VehicleRow row) => sameModelName(row.model, model))
          .map(_toCandidate)
          .toList();
    } catch (e) {
      throw MaintenanceFailure.unknown(e);
    }
  }

  /// Single row by primary key -- the canonical display-name lookup.
  ///
  /// Returns null when the vehicleId is not in the local catalog (rare: only
  /// possible if reference data has not hydrated yet for this id).
  Future<VehicleRow?> findById(String vehicleId) async {
    return (_db.select(_db.vehicles)
          ..where((Vehicles t) => t.vehicleId.equals(vehicleId)))
        .getSingleOrNull();
  }

  /// The canonical display name for a vehicle row.
  ///
  /// "$brand $model" when variant is null, blank, or "Standard".
  /// "$brand $model $variant" otherwise.
  static String displayName(VehicleRow row) {
    final variant = (row.variant ?? '').trim();
    if (variant.isEmpty ||
        variant.toLowerCase() == 'standard') {
      return '${row.brand} ${row.model}';
    }
    return '${row.brand} ${row.model} $variant';
  }

  static VehicleCandidate _toCandidate(VehicleRow row) => VehicleCandidate(
    vehicleId: row.vehicleId,
    brand: row.brand,
    model: row.model,
    variant: row.variant,
    productionFrom: row.productionFrom,
    productionTo: row.productionTo,
    engineDisplacement: row.engineDisplacement,
  );
}
