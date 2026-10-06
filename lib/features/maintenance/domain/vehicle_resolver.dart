// T-104 -- the Vehicle Resolver.
//
// Local, deterministic, offline. Brand + Model + Variant + Year + optional
// Displacement in; exactly one of resolved / unresolved / dataIntegrityFailure
// out. Nothing else: Section 9's result type is closed, so there is no
// `ambiguous`, no `pending`, no `error`, and indistinguishable candidates are
// a dataIntegrityFailure rather than a fourth status.
//
// Pure by construction. No Drift import, no Firebase import, no Flutter
// import, and no clock: "current calendar year" arrives as an int, which is
// the whole of what Sections 3 and 4 need, and it makes every test below
// deterministic without a fake or an injectable clock. The candidate list
// arrives from the data layer for the same kind of reason -- see
// domain/models/vehicle_candidate.dart for why this cannot be a query.
//
// Every dataIntegrityFailure below is a plain `return` from a function that
// has touched nothing, which is how Section 10's "side-effect free" holds
// structurally rather than by discipline. Creating the unresolved capture is
// the caller's job per Section 11; see data/vehicle_resolution_service.dart.
//
// The order of the checks is itself a decision: Section 16 fixes no precedence
// when two inputs are malformed at once, so input shape is judged first and
// the catalog is not consulted until it passes. A blank brand with a future
// year is a dataIntegrityFailure either way, so the choice only affects which
// diagnostic an internal log would carry -- but it still has to be written
// down rather than left to the order the code happened to grow in.

import 'models/vehicle_candidate.dart';

/// The canonical variant. Every blank variant, and every requested variant
/// that does not exist at all for the brand and model, resolves to this.
const String standardVariant = 'Standard';

/// Section 3's floor. The ceiling is the current calendar year, passed in.
const int minSelectableYear = 1000;

/// Section 6's grouping window and Section 7's candidate-matching window are
/// the same 1 cc, inclusive at both ends.
const double displacementToleranceCc = 1.0;

/// The locked model rule: the same tokens, in any order, with or without
/// whitespace.
///
/// Section 1's normalization is trim + case-insensitive, and the comparison
/// is order-insensitive at the token level in both directions: the
/// sorted-token key equates spaced reorderings (`Duke 390` == `390 Duke`),
/// and the partition check below equates whitespace-joined spellings with
/// the same token multiset (`duke390` and `390duke` both == `Duke 390` ==
/// `390 Duke`). Either comparison matching is a match.
///
/// The tokens are compared as a multiset: sorted, never de-duplicated, and
/// never resized. Nothing may be added, removed or substituted, so
/// `390 Duke` matches none of `Duke`, `390 Duke R`, `Duke 390 GT`,
/// `390 Adventure` or `390 390 Duke` -- and a joined spelling must consume
/// exactly the same multiset, so `R 51` never matches `R 15` and `1R5`
/// never matches `R 15`. Only `\s` is ever skipped -- dashes, underscores
/// and all other punctuation are characters like any other, so `R-15`
/// never matches `R15`. No fuzzy distance, no substring match, no aliases.
///
/// Used for the model only. Brand and variant keep whole-string comparison.
bool sameModelName(String a, String b) {
  if (_modelKey(a) == _modelKey(b)) return true;
  final List<String> aTokens = _tokens(a);
  final List<String> bTokens = _tokens(b);
  return _canSegment(_flatKey(a), bTokens) ||
      _canSegment(_flatKey(b), aTokens);
}

/// The sorted tokens, rejoined. Safe as a key because a token cannot itself
/// contain whitespace, so two different token lists cannot collide on one
/// string.
String _modelKey(String model) =>
    (model.trim().toLowerCase().split(_whitespaceRun)..sort()).join(' ');

/// The whitespace-stripped form: trim, lowercase, delete every whitespace
/// run. Only `\s` is removed — dashes, underscores and every other
/// character are preserved exactly.
String _flatKey(String model) =>
    model.trim().toLowerCase().replaceAll(_whitespaceRun, '');

/// The whitespace-split tokens, lowercased. Shared by [_modelKey] and the
/// partition check so both comparisons segment identically.
List<String> _tokens(String model) =>
    model.trim().toLowerCase().split(_whitespaceRun);

/// True when [flat] -- a whitespace-stripped model string -- can be split
/// into exactly the token multiset [tokens], each token used once, in any
/// order, with nothing left over. Backtracking over a handful of short
/// tokens; the boolean result is deterministic regardless of try order.
bool _canSegment(String flat, List<String> tokens) {
  final List<String> sorted = [...tokens]..sort();
  return _segmentInto(flat, 0, sorted);
}

bool _segmentInto(String flat, int pos, List<String> remaining) {
  if (remaining.isEmpty) return pos == flat.length;
  for (int i = 0; i < remaining.length; i++) {
    final String token = remaining[i];
    final List<String> rest = [...remaining]..removeAt(i);
    // An empty token (from a blank input) consumes nothing; blanks are
    // rejected upstream, so this only keeps the helper total.
    if (token.isEmpty) {
      if (_segmentInto(flat, pos, rest)) return true;
    } else if (pos < flat.length && flat.startsWith(token, pos)) {
      if (_segmentInto(flat, pos + token.length, rest)) return true;
    }
  }
  return false;
}

/// Hoisted: a lookup compares one query against a brand's whole slice, and
/// there is no reason to recompile this per row.
final RegExp _whitespaceRun = RegExp(r'\s+');

/// The three outcomes, and there are only three.
enum VehicleResolutionStatus { resolved, unresolved, dataIntegrityFailure }

/// The closed result of a resolution attempt.
///
/// One class with three constructors rather than a sealed hierarchy, following
/// the reasoning already recorded in maintenance_failure.dart: the codebase
/// prefers a flat type with a status field over a hierarchy that has to be
/// exhaustively switched at every call site.
///
/// The invariant `status == resolved <=> vehicleId != null` is enforced by the
/// constructors -- only [VehicleResolution.resolved] assigns an identifier,
/// and it refuses a blank one, because a blank id would be a fabricated id.
class VehicleResolution {
  const VehicleResolution.resolved(String id)
    : assert(id.length > 0, 'a blank vehicleId would be a fabricated one'),
      status = VehicleResolutionStatus.resolved,
      vehicleId = id;

  /// A legitimate, valid selection that the current catalog cannot safely
  /// resolve. The caller records a capture; the resolver does not.
  const VehicleResolution.unresolved()
    : status = VehicleResolutionStatus.unresolved,
      vehicleId = null;

  /// Malformed input, or catalog data that cannot be trusted. Carries no
  /// diagnostics and causes no writes.
  const VehicleResolution.dataIntegrityFailure()
    : status = VehicleResolutionStatus.dataIntegrityFailure,
      vehicleId = null;

  final VehicleResolutionStatus status;

  /// Non-null if and only if [status] is [VehicleResolutionStatus.resolved].
  final String? vehicleId;

  bool get isResolved => status == VehicleResolutionStatus.resolved;
  bool get isUnresolved => status == VehicleResolutionStatus.unresolved;
  bool get isDataIntegrityFailure =>
      status == VehicleResolutionStatus.dataIntegrityFailure;

  @override
  String toString() => vehicleId == null
      ? 'VehicleResolution(${status.name})'
      : 'VehicleResolution(${status.name}, $vehicleId)';
}

/// What the rider selected, exactly as selected.
///
/// Brand, model and variant stay nullable and untrimmed on purpose: Section 1's
/// blank cases have to be expressible, and normalising at the boundary would
/// make them unreachable from a test.
class VehicleQuery {
  const VehicleQuery({
    this.brand,
    this.model,
    this.variant,
    required this.selectedYear,
    this.selectedDisplacement,
  });

  final String? brand;
  final String? model;

  /// Null or blank means the rider did not choose one, which Section 2 reads
  /// as Standard.
  final String? variant;

  final int selectedYear;

  /// Null means "I don't know", which omits displacement filtering entirely.
  /// Any non-null value must be one of the currently available groups.
  final double? selectedDisplacement;

  @override
  String toString() =>
      'VehicleQuery($brand, $model, variant: $variant, year: $selectedYear, '
      'cc: $selectedDisplacement)';
}

/// The effective variant, plus the original request when Section 2's fallback
/// fired.
///
/// Public because Section 9 forbids returning the variant in the resolution
/// result while Section 11 requires the caller to store it: one rule, one
/// implementation, two entry points.
class VariantResolution {
  const VariantResolution({
    required this.variant,
    required this.requestedVariant,
  });

  /// The effective, canonical variant -- catalog spelling when the requested
  /// variant exists, `Standard` otherwise.
  final String variant;

  /// The rider's original non-Standard variant, set only when the fallback
  /// fired. Null on every other path, including when the rider asked for
  /// Standard or asked for nothing.
  final String? requestedVariant;

  bool get fellBackToStandard => requestedVariant != null;

  @override
  String toString() =>
      'VariantResolution($variant, requested: $requestedVariant)';
}

/// Section 8's deterministic resolution, and the Section 6 grouping the UI
/// needs to offer displacement options in the first place.
///
/// Stateless and const, like ReminderCalculator.
class VehicleResolver {
  const VehicleResolver();

  /// Resolves one selection against one candidate list.
  ///
  /// [candidates] is normally every catalog row sharing the brand and model,
  /// but the brand and model are re-checked here regardless, so the function is
  /// correct against an unfiltered list too and stays testable with no
  /// database at all.
  VehicleResolution resolve({
    required VehicleQuery query,
    required List<VehicleCandidate> candidates,
    required int currentYear,
  }) {
    final _Filtered filtered = _filter(
      query: query,
      candidates: candidates,
      currentYear: currentYear,
    );
    final VehicleResolution? stop = filtered.stop;
    if (stop != null) return stop;

    // Sections 5-7. A null selected displacement skips this step entirely; it
    // is not a filter that matches everything, it is no filter at all.
    List<VehicleCandidate> pool = filtered.applicable;
    final double? selected = query.selectedDisplacement;
    if (selected != null) {
      final DisplacementGroup? group = _groupContaining(
        _groupsFor(filtered.applicable),
        selected,
      );
      // Section 7: a valid number that is not one of the currently available
      // groups fails. Not the closest group, not a newly invented group, not
      // unresolved, and no capture.
      if (group == null) return const VehicleResolution.dataIntegrityFailure();
      pool = filtered.applicable
          .where(
            (VehicleCandidate c) =>
                c.engineDisplacement != null &&
                group.contains(c.engineDisplacement!),
          )
          .toList();
      // Never empty: the group's values were read off these very records.
    }

    // Section 8.
    if (pool.length == 1) {
      return VehicleResolution.resolved(pool.single.vehicleId);
    }

    // The one defined tie-break, and the only one. Never insertion order,
    // never vehicleId order, never lastVerified, never the closest
    // displacement.
    final List<VehicleCandidate> startingThisYear = pool
        .where((VehicleCandidate c) => c.productionFrom == query.selectedYear)
        .toList();
    if (startingThisYear.length == 1) {
      return VehicleResolution.resolved(startingThisYear.single.vehicleId);
    }

    // Genuinely indistinguishable after every rule that exists.
    return const VehicleResolution.dataIntegrityFailure();
  }

  /// Section 2's variant rules, in isolation.
  ///
  /// [brandModelCandidates] must be every catalog row for the brand and model,
  /// at every year: the existence question is deliberately asked across all
  /// years, because a variant that exists but is wrong for the selected year is
  /// unresolved, while a variant that exists nowhere falls back to Standard.
  VariantResolution resolveVariant({
    required String? requested,
    required Iterable<VehicleCandidate> brandModelCandidates,
  }) {
    final String trimmed = (requested ?? '').trim();
    if (trimmed.isEmpty || _sameText(trimmed, standardVariant)) {
      return const VariantResolution(
        variant: standardVariant,
        requestedVariant: null,
      );
    }
    for (final VehicleCandidate candidate in brandModelCandidates) {
      final String canonical = canonicalVariant(candidate.variant);
      if (_sameText(canonical, trimmed)) {
        // Catalog spelling wins: Section 11 stores the canonical variant, not
        // whatever casing the rider happened to type.
        return VariantResolution(variant: canonical, requestedVariant: null);
      }
    }
    // Absent for this brand and model at any year: fall back to Standard and
    // remember what was asked for. Never substitute another named variant,
    // and fall back whether or not the rider chose it explicitly.
    return VariantResolution(
      variant: standardVariant,
      requestedVariant: trimmed,
    );
  }

  /// A catalog row naming no variant is a Standard row. (Locked reading,
  /// confirmed 5 Sep 2026.)
  String canonicalVariant(String? variant) {
    final String trimmed = (variant ?? '').trim();
    return trimmed.isEmpty ? standardVariant : trimmed;
  }

  /// Section 6's deduplicated displacement options for the current selection.
  ///
  /// Empty when there is nothing to ask about -- no applicable records, or no
  /// applicable record carrying a valid displacement -- in which case the UI
  /// skips the displacement step rather than showing an empty chooser.
  List<DisplacementGroup> displacementGroups({
    required VehicleQuery query,
    required List<VehicleCandidate> candidates,
    required int currentYear,
  }) {
    final _Filtered filtered = _filter(
      query: query,
      candidates: candidates,
      currentYear: currentYear,
    );
    if (filtered.stop != null) return const <DisplacementGroup>[];
    return _groupsFor(filtered.applicable);
  }

  /// Section 6: "I don't know" is offered only when there is a real ambiguity
  /// to be unsure about. One group means one option and no escape hatch.
  bool offerDontKnow(List<DisplacementGroup> groups) => groups.length >= 2;

  /// Sections 1 to 4, shared by [resolve] and [displacementGroups] so the two
  /// entry points cannot drift apart.
  _Filtered _filter({
    required VehicleQuery query,
    required List<VehicleCandidate> candidates,
    required int currentYear,
  }) {
    // Sections 1, 3 and 7: input shape, judged before the catalog is consulted
    // at all. Nothing here can guess or invent a missing value.
    final String brand = (query.brand ?? '').trim();
    final String model = (query.model ?? '').trim();
    if (brand.isEmpty || model.isEmpty) {
      return _Filtered.stop(const VehicleResolution.dataIntegrityFailure());
    }
    if (query.selectedYear < minSelectableYear ||
        query.selectedYear > currentYear) {
      // Section 3: a future year is invalid, and no other year is tried.
      return _Filtered.stop(const VehicleResolution.dataIntegrityFailure());
    }
    final double? selected = query.selectedDisplacement;
    if (selected != null && !_isValidDisplacement(selected)) {
      // Zero, negative, or NaN. A well-formed but unavailable value is judged
      // later, against the groups it is required to belong to.
      return _Filtered.stop(const VehicleResolution.dataIntegrityFailure());
    }

    // Section 1: case-insensitive on trimmed values. The brand is compared
    // whole; the model matches on the same token multiset in any order,
    // with or without whitespace -- see [sameModelName], which is the only
    // part of this rule the token-order and whitespace decisions changed.
    // Dashes, underscores and other punctuation are never normalized.
    final List<VehicleCandidate> byBrandModel = candidates
        .where(
          (VehicleCandidate c) =>
              _sameText(c.brand, brand) && sameModelName(c.model, model),
        )
        .toList();
    if (byBrandModel.isEmpty) {
      // A non-blank brand or model that the catalog simply does not carry.
      return _Filtered.stop(const VehicleResolution.unresolved());
    }

    // Section 2.
    final VariantResolution variant = resolveVariant(
      requested: query.variant,
      brandModelCandidates: byBrandModel,
    );
    final List<VehicleCandidate> byVariant = byBrandModel
        .where(
          (VehicleCandidate c) =>
              _sameText(canonicalVariant(c.variant), variant.variant),
        )
        .toList();
    if (byVariant.isEmpty) {
      // Only reachable when the fallback landed on Standard and this brand and
      // model have no Standard row: an existing variant always leaves rows
      // here, and substituting some other named variant is forbidden.
      return _Filtered.stop(const VehicleResolution.unresolved());
    }

    // Section 4. Boundaries are inclusive at both ends. A record with unusable
    // boundaries is excluded from the candidate set, never repaired, and a
    // mixed set keeps the usable records and ignores the rest.
    final List<VehicleCandidate> boundaryValid = byVariant
        .where((VehicleCandidate c) => _hasValidBoundaries(c, currentYear))
        .toList();
    final List<VehicleCandidate> applicable = boundaryValid
        .where((VehicleCandidate c) => _coversYear(c, query.selectedYear))
        .toList();
    if (applicable.isEmpty) {
      // Strict reading, confirmed 5 Sep 2026: the failure is reserved for the
      // case where every matching record has invalid boundaries. byVariant is
      // non-empty here, so an empty boundaryValid means exactly that. If any
      // record's boundaries are sound and none of them covers the year, the
      // selection is merely unresolved -- and no other year is tried.
      return _Filtered.stop(
        boundaryValid.isEmpty
            ? const VehicleResolution.dataIntegrityFailure()
            : const VehicleResolution.unresolved(),
      );
    }
    return _Filtered.records(applicable);
  }

  /// Section 6's transitive grouping.
  List<DisplacementGroup> _groupsFor(List<VehicleCandidate> applicable) {
    // One entry per record rather than per distinct value: the representative
    // is decided by how many records carry the value, so the duplicates have
    // to survive this far.
    final List<double> perRecord =
        applicable
            .map((VehicleCandidate c) => c.engineDisplacement)
            .whereType<double>()
            .where(_isValidDisplacement)
            .toList()
          ..sort();
    if (perRecord.isEmpty) return const <DisplacementGroup>[];

    final List<List<double>> buckets = <List<double>>[
      <double>[perRecord.first],
    ];
    for (int i = 1; i < perRecord.length; i++) {
      // Compared against the previous sorted value, which is what makes the
      // rule transitive: 398.0, 398.9 and 399.5 form one group even though the
      // two ends are 1.5 cc apart. A gap wider than 1 cc starts a new group,
      // and groups therefore never overlap.
      if (perRecord[i] - perRecord[i - 1] <=
          displacementToleranceCc + _displacementEpsilon) {
        buckets.last.add(perRecord[i]);
      } else {
        buckets.add(<double>[perRecord[i]]);
      }
    }
    return buckets.map(_toGroup).toList();
  }

  DisplacementGroup _toGroup(List<double> bucket) {
    final List<double> distinct = bucket.toSet().toList()..sort();
    double representative = distinct.first;
    int best = -1;
    for (final double value in distinct) {
      final int count = bucket.where((double v) => v == value).length;
      // Strictly greater, walking upwards, so a tie keeps the lowest value.
      if (count > best) {
        best = count;
        representative = value;
      }
    }
    return DisplacementGroup(representative: representative, values: distinct);
  }

  DisplacementGroup? _groupContaining(
    List<DisplacementGroup> groups,
    double displacement,
  ) {
    for (final DisplacementGroup group in groups) {
      if (group.contains(displacement)) return group;
    }
    return null;
  }

  /// Section 4's validity rules. A null [VehicleCandidate.productionTo] is
  /// valid and open-ended; everything else has to be a four-digit year no later
  /// than the current one, and the end cannot precede the start.
  bool _hasValidBoundaries(VehicleCandidate candidate, int currentYear) {
    final int? from = candidate.productionFrom;
    if (from == null || !_isValidYear(from, currentYear)) return false;
    final int? to = candidate.productionTo;
    if (to == null) return true;
    return _isValidYear(to, currentYear) && to >= from;
  }

  bool _coversYear(VehicleCandidate candidate, int year) {
    final int from = candidate.productionFrom!;
    final int? to = candidate.productionTo;
    return year >= from && (to == null || year <= to);
  }

  static bool _isValidYear(int year, int currentYear) =>
      year >= minSelectableYear && year <= 9999 && year <= currentYear;

  static bool _isValidDisplacement(double cc) => cc.isFinite && cc > 0;

  /// Case-insensitive on trimmed values, and nothing more: internal spaces and
  /// punctuation are meaningful and preserved.
  static bool _sameText(String a, String b) =>
      a.trim().toLowerCase() == b.trim().toLowerCase();
}

/// Either a status to return at once, or the applicable records.
class _Filtered {
  const _Filtered.stop(this.stop) : applicable = const <VehicleCandidate>[];
  const _Filtered.records(this.applicable) : stop = null;

  final VehicleResolution? stop;
  final List<VehicleCandidate> applicable;
}

/// Slack for the 1 cc comparison. Displacements are cc values with two
/// decimals, so 1e-9 sits orders of magnitude below any real gap, while being
/// enough that 399.63 - 398.63 -- which a double computes as
/// 1.0000000000000568 -- still counts as inclusive.
const double _displacementEpsilon = 1e-9;
