// T-306 — warranty rule domain model and converter.
//
// Mirrors `warrantyRules/{brand}` (brand-level policy, one document per
// brand slug) as hydrated into the local WarrantyRules table. Parsing is
// strict the T-103 way: malformed documents throw loudly rather than
// degrading into a silent nothing — a missing warranty answer must be
// an explicit unknown downstream (T-308), never a swallowed parse.
//
// Identifier convention (T-306 decision, the one convention): a warranty
// document id is the slug of its brand — lowercase, whitespace runs
// collapsed to single underscores (`Royal Enfield` → `royal_enfield`).
// The slug is always DERIVED from the vehicle document's brand, never
// stored separately and never guessed: seed data, converter, and lookup
// all meet at [brandSlug].

/// Derives the canonical warranty document id from a vehicle brand.
///
/// `KTM` → `ktm`, `Royal Enfield` → `royal_enfield`. Lowercase with
/// whitespace runs collapsed to single underscores; leading/trailing
/// whitespace trimmed. Anything else in the brand passes through
/// untouched — narrowing the character set further would risk rejecting
/// a real manufacturer name, and the validation step catches genuine
/// mismatches instead.
String brandSlug(String brand) =>
    brand.trim().toLowerCase().split(RegExp(r'\s+')).join('_');

/// One condition on a warranty policy (e.g. scheduled-service or
/// modification clauses). Display + severity only; T-308 interprets.
class WarrantyCondition {
  const WarrantyCondition({
    required this.type,
    required this.description,
    required this.severity,
  });

  final String type;
  final String description;
  final String severity;

  factory WarrantyCondition.fromMap(Map<String, dynamic> map) {
    return WarrantyCondition(
      type: map['type'] as String,
      description: map['description'] as String,
      severity: map['severity'] as String,
    );
  }
}

class WarrantyRule {
  const WarrantyRule({
    required this.brandId,
    required this.brand,
    this.warrantyPeriodMonths,
    this.warrantyPeriodKm,
    this.paidServiceWindowDays,
    required this.disclaimerNote,
    this.conditions = const [],
    required this.source,
    required this.lastVerified,
  });

  /// The document id (brand slug). Must equal [brandSlug] of [brand] —
  /// enforced by validation, not assumed here.
  final String brandId;

  /// Display brand, e.g. `KTM`. Raw form, never slugified in place.
  final String brand;

  final int? warrantyPeriodMonths;
  final int? warrantyPeriodKm;
  final int? paidServiceWindowDays;
  final String disclaimerNote;
  final List<WarrantyCondition> conditions;
  final Map<String, dynamic> source;
  final String lastVerified;

  static int? _asIntOrNull(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is double && value == value.truncateToDouble()) {
      return value.toInt();
    }
    throw FormatException('expected int-or-null, got $value');
  }

  /// Parses a warranty document map. Throws [FormatException] on any
  /// malformed field — callers translate to the typed failure, so a bad
  /// document aborts loudly instead of becoming a silent nothing.
  factory WarrantyRule.fromMap(String brandId, Map<String, dynamic> data) {
    int? periodMonths;
    int? periodKm;
    int? windowDays;
    try {
      periodMonths = _asIntOrNull(data['warrantyPeriodMonths']);
      periodKm = _asIntOrNull(data['warrantyPeriodKm']);
      windowDays = _asIntOrNull(data['paidServiceWindowDays']);
    } on FormatException catch (e) {
      throw FormatException('warranty $brandId: ${e.message}');
    }
    final rawConditions = data['conditions'];
    final conditions = <WarrantyCondition>[];
    if (rawConditions != null) {
      if (rawConditions is! List) {
        throw FormatException('warranty $brandId: conditions is not a list');
      }
      for (final entry in rawConditions) {
        conditions.add(
          WarrantyCondition.fromMap(entry as Map<String, dynamic>),
        );
      }
    }
    final source = data['source'];
    if (source is! Map<String, dynamic>) {
      throw FormatException('warranty $brandId: source is not a map');
    }
    return WarrantyRule(
      brandId: brandId,
      brand: data['brand'] as String,
      warrantyPeriodMonths: periodMonths,
      warrantyPeriodKm: periodKm,
      paidServiceWindowDays: windowDays,
      disclaimerNote: data['disclaimerNote'] as String,
      conditions: conditions,
      source: source,
      lastVerified: data['lastVerified'] as String,
    );
  }
}
