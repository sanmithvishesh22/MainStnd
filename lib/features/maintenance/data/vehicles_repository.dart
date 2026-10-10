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
  /// [model] is matched by [sameModelName] -- the same alphanumeric content
  /// in any order, ignoring case, whitespace, and punctuation -- so the rule
  /// holds on the way out of the database as well as inside the resolver.
  /// Narrowing the model in SQL would have decided it here instead,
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

  /// Distinct canonical brands in the local catalog, alphabetical
  /// (case-insensitive). Discovery only: the T-104 resolver stays the final
  /// authority, and nothing here invents a brand.
  Future<List<String>> distinctBrands() async {
    try {
      final List<VehicleRow> rows = await _db.select(_db.vehicles).get();
      return _canonicalOptions(rows.map((VehicleRow r) => r.brand));
    } catch (e) {
      throw MaintenanceFailure.unknown(e);
    }
  }

  /// Distinct canonical models for one brand, alphabetical
  /// (case-insensitive). Brand narrows in SQL exactly like [candidatesFor];
  /// the same [sameModelName] rule is not needed here because options are
  /// listed, not matched.
  Future<List<String>> modelsForBrand(String brand) async {
    final String wantedBrand = brand.trim().toLowerCase();
    if (wantedBrand.isEmpty) return const <String>[];
    try {
      final List<VehicleRow> rows =
          await (_db.select(_db.vehicles)..where(
                (Vehicles t) => t.brand.lower().equals(wantedBrand),
              ))
              .get();
      return _canonicalOptions(rows.map((VehicleRow r) => r.model));
    } catch (e) {
      throw MaintenanceFailure.unknown(e);
    }
  }

  /// Distinct canonical variants for one brand and model, `Standard` first
  /// and the rest alphabetical (case-insensitive). A null or blank catalog
  /// variant counts as `Standard`, mirroring the resolver's canonical rule;
  /// spellings that differ only by case or surrounding space collapse to one
  /// deterministic display name (see [_canonicalOptions]), while genuinely
  /// different variants all stay listed.
  Future<List<String>> variantsForBrandModel({
    required String brand,
    required String model,
  }) async {
    try {
      final List<VehicleRow> rows = await _brandModelRows(
        brand: brand,
        model: model,
      );
      return _canonicalOptions(
        rows.map(
          (VehicleRow r) => const VehicleResolver().canonicalVariant(r.variant),
        ),
        // The standard group always displays the contract's canonical
        // `Standard` spelling (the value Section 2 and Section 11 store),
        // however the underlying rows happen to case it -- and stays first.
        fixed: <String, String>{standardVariant.toLowerCase(): standardVariant},
        first: standardVariant,
      );
    } catch (e) {
      throw MaintenanceFailure.unknown(e);
    }
  }

  /// Distinct displacements (ascending) for one brand, model, and variant.
  /// The variant compares canonically and case-insensitively, with a blank
  /// request reading as `Standard` -- the same rule the resolver applies, so
  /// an auto-filled value can never disagree with a later resolution. Empty
  /// when nothing matches; the caller (never this method) decides what an
  /// empty or multi-valued answer means for the form.
  Future<List<double>> displacementsForBrandModelVariant({
    required String brand,
    required String model,
    required String variant,
  }) async {
    try {
      final String wanted =
          const VehicleResolver().canonicalVariant(variant).toLowerCase();
      final List<VehicleRow> rows = await _brandModelRows(
        brand: brand,
        model: model,
      );
      final List<double> values =
          rows
              .where(
                (VehicleRow r) =>
                    const VehicleResolver()
                        .canonicalVariant(r.variant)
                        .toLowerCase() ==
                    wanted,
              )
              .map((VehicleRow r) => r.engineDisplacement)
              .toSet()
              .toList()
            ..sort();
      return values;
    } catch (e) {
      throw MaintenanceFailure.unknown(e);
    }
  }

  /// Sorted, deduplicated production years for one brand, model, and
  /// variant, expanded from each matching record's production range.
  /// Both endpoints are included; a null `productionTo` means the model is
  /// still in production, so the inclusive upper bound is [currentYear] --
  /// never the future. Multiple records combine without preferring any one:
  /// every valid range contributes its years. A record contributes nothing
  /// when its lower bound is missing or unusable, or when its end precedes
  /// its start -- the same safe-failure policy the resolver applies to
  /// boundary-invalid records, so a generated list can never disagree with
  /// a later resolution. Empty when no record yields a range; the caller
  /// shows guidance instead of inventing options. [currentYear] arrives as
  /// a parameter (never hardcoded) for the same testability reason the
  /// resolver takes it.
  Future<List<int>> productionYearsForBrandModelVariant({
    required String brand,
    required String model,
    required String variant,
    required int currentYear,
  }) async {
    try {
      final String wanted =
          const VehicleResolver().canonicalVariant(variant).toLowerCase();
      final List<VehicleRow> rows = await _brandModelRows(
        brand: brand,
        model: model,
      );
      final Set<int> years = <int>{};
      for (final VehicleRow row in rows) {
        if (const VehicleResolver()
                .canonicalVariant(row.variant)
                .toLowerCase() !=
            wanted) {
          continue;
        }
        final int from = row.productionFrom;
        if (from < 1000 || from > 9999 || from > currentYear) continue;
        final int? to = row.productionTo;
        if (to != null && (to < 1000 || to > 9999 || to < from)) continue;
        final int upper = to == null || to > currentYear ? currentYear : to;
        for (int year = from; year <= upper; year++) {
          years.add(year);
        }
      }
      final List<int> sorted = years.toList()..sort();
      return sorted;
    } catch (e) {
      throw MaintenanceFailure.unknown(e);
    }
  }
  /// The brand's slice narrowed to one model by [sameModelName], shared by
  /// the variant, displacement, and year lookups so suggestion identity and
  /// resolution can never disagree about which rows belong together.
  Future<List<VehicleRow>> _brandModelRows({
    required String brand,
    required String model,
  }) async {
    final String wantedBrand = brand.trim().toLowerCase();
    if (wantedBrand.isEmpty || model.trim().isEmpty) {
      return const <VehicleRow>[];
    }
    final List<VehicleRow> rows =
        await (_db.select(_db.vehicles)..where(
              (Vehicles t) => t.brand.lower().equals(wantedBrand),
            ))
            .get();
    return rows.where((VehicleRow row) => sameModelName(row.model, model)).toList();
  }

  /// One display spelling per case-insensitive value: [fixed] supplies the
  /// spelling for a whole group when the contract names one (the standard
  /// variant group always displays `Standard`); otherwise the most frequent
  /// trimmed spelling wins, and a tie keeps the lexicographically smallest,
  /// so equivalent catalog rows deduplicate deterministically instead of by
  /// insertion order. Blank values contribute nothing. When [first] names a
  /// value that survived, it moves to the head; the rest stay alphabetical
  /// (case-insensitive).
  static List<String> _canonicalOptions(
    Iterable<String> values, {
    Map<String, String> fixed = const <String, String>{},
    String? first,
  }) {
    final Map<String, List<String>> groups = <String, List<String>>{};
    for (final String value in values) {
      final String trimmed = value.trim();
      if (trimmed.isEmpty) continue;
      groups.putIfAbsent(trimmed.toLowerCase(), () => <String>[]).add(trimmed);
    }
    String pick(String key, List<String> spellings) {
      final String? contract = fixed[key];
      if (contract != null) return contract;
      String best = spellings.first;
      int bestCount = -1;
      for (final String spelling in spellings.toSet()) {
        final int count =
            spellings.where((String s) => s == spelling).length;
        if (count > bestCount ||
            (count == bestCount && spelling.compareTo(best) < 0)) {
          best = spelling;
          bestCount = count;
        }
      }
      return best;
    }

    final List<String> options =
        groups.entries.map((e) => pick(e.key, e.value)).toList()
          ..sort(
            (String a, String b) =>
                a.toLowerCase().compareTo(b.toLowerCase()),
          );
    if (first != null && options.remove(first)) options.insert(0, first);
    return options;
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
