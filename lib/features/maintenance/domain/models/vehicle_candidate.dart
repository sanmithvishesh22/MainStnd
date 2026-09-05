// T-104 -- the resolver's view of one catalog row.
//
// Deliberately not VehicleRow. Three cases the locked test matrix requires --
// a missing productionFrom, an invalid productionFrom, and an applicable
// record carrying no valid displacement -- cannot exist in a hydrated Drift
// row: `productionFrom` is integer() NOT NULL, `engineDisplacement` is real()
// NOT NULL, and reference_data_hydrator's _asInt/_asDouble would throw a
// TypeError long before such a row landed. Widening those three fields to
// nullable here is what makes those arms of Sections 4 and 5 reachable at
// all, and it is why the matching algorithm is a pure function over a
// supplied list rather than a query.
//
// Seven fields, and no more. `lastVerified`, `generation`, `status`, `source`
// and the rest are absent by construction rather than by discipline: Section 8
// forbids resolving by lastVerified or by insertion order, and the cheapest
// way to guarantee that is a domain type that cannot see either.

/// One candidate vehicle record, as the resolver sees it.
class VehicleCandidate {
  const VehicleCandidate({
    required this.vehicleId,
    required this.brand,
    required this.model,
    this.variant,
    this.productionFrom,
    this.productionTo,
    this.engineDisplacement,
  });

  /// The human-authored catalog identifier. Never derived: the two seeded rows
  /// use two different conventions (`ktm_390_duke_399` carries a rounded
  /// displacement and drops the variant, `bajaj_pulsar_ns200` carries no
  /// displacement at all), so field matching is the only way in.
  final String vehicleId;

  final String brand;
  final String model;

  /// Null or blank reads as `Standard` -- a catalog row that names no variant
  /// is a Standard row. (Locked reading, confirmed 5 Sep 2026.)
  final String? variant;

  /// Null models the "missing productionFrom" arm of Section 4, which the
  /// database itself cannot express.
  final int? productionFrom;

  /// Null is valid and means open-ended: a model still in production.
  final int? productionTo;

  /// Null, zero, negative or NaN all mean "no valid displacement". Section 5:
  /// a record is not invalid merely for lacking one -- it drops out of a
  /// displacement-filtered set and survives every other path.
  final double? engineDisplacement;

  @override
  String toString() =>
      'VehicleCandidate($vehicleId, $brand $model, variant: $variant, '
      'production: $productionFrom-$productionTo, cc: $engineDisplacement)';
}

/// One deduplicated displacement option, per Section 6.
///
/// [values] holds every distinct canonical displacement in the group, so
/// selecting the option selects the whole group rather than only its
/// [representative]; the underlying vehicle records stay separate candidates.
class DisplacementGroup {
  const DisplacementGroup({required this.representative, required this.values});

  /// The value shown in the UI: the canonical displacement appearing on the
  /// most underlying records, and on a tie the lowest of them.
  final double representative;

  /// Ascending, distinct.
  final List<double> values;

  /// Exact equality on purpose. A selected displacement is required to be a
  /// catalog-derived option, so it arrives bit-identical to a value in here;
  /// Section 7's tolerance is a grouping predicate, not a membership fudge.
  bool contains(double displacement) =>
      values.any((double value) => value == displacement);

  @override
  String toString() => 'DisplacementGroup($representative, $values)';
}
