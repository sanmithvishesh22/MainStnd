// T-104 Section 16 -- the resolver's own test matrix.
//
// No database, no mocks, no fakes: the resolver is a pure function over a
// supplied candidate list, so every case is a literal list built here. That is
// also the only way most of this matrix is reachable at all -- the two seeded
// catalog rows are different brands, both Standard, both open-ended, so no
// multi-candidate, tie-break, grouping or indistinguishable case exists in the
// real dataset, and three of Section 16's cases (missing productionFrom,
// invalid productionFrom, no valid displacement) cannot even be represented in
// a hydrated Drift row because those columns are NOT NULL.
//
// `currentYear` is a plain int for the same reason: no clock, no fake, and a
// future year is future relative to a value the test states out loud.

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/maintenance/domain/models/vehicle_candidate.dart';
import 'package:mainstnd/features/maintenance/domain/vehicle_resolver.dart';

const VehicleResolver resolver = VehicleResolver();

/// The year every test below treats as "now".
const int thisYear = 2026;

VehicleCandidate candidate({
  String vehicleId = 'ktm_390_duke_399',
  String brand = 'KTM',
  String model = '390 Duke',
  String? variant = 'Standard',
  int? productionFrom = 2020,
  int? productionTo,
  double? engineDisplacement = 398.63,
}) {
  return VehicleCandidate(
    vehicleId: vehicleId,
    brand: brand,
    model: model,
    variant: variant,
    productionFrom: productionFrom,
    productionTo: productionTo,
    engineDisplacement: engineDisplacement,
  );
}

VehicleResolution resolve(
  List<VehicleCandidate> candidates, {
  String? brand = 'KTM',
  String? model = '390 Duke',
  String? variant,
  int year = 2024,
  double? cc,
}) {
  return resolver.resolve(
    query: VehicleQuery(
      brand: brand,
      model: model,
      variant: variant,
      selectedYear: year,
      selectedDisplacement: cc,
    ),
    candidates: candidates,
    currentYear: thisYear,
  );
}

List<DisplacementGroup> groupsFor(
  List<VehicleCandidate> candidates, {
  int year = 2024,
}) {
  return resolver.displacementGroups(
    query: VehicleQuery(
      brand: 'KTM',
      model: '390 Duke',
      selectedYear: year,
    ),
    candidates: candidates,
    currentYear: thisYear,
  );
}

void main() {
  group('INPUT', () {
    test('a blank brand is a data integrity failure', () {
      expect(
        resolve(<VehicleCandidate>[candidate()], brand: '   ').status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
      expect(
        resolve(<VehicleCandidate>[candidate()], brand: null).status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
    });

    test('a blank model is a data integrity failure', () {
      expect(
        resolve(<VehicleCandidate>[candidate()], model: '').status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
      expect(
        resolve(<VehicleCandidate>[candidate()], model: null).status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
    });

    test('a non-blank brand the catalog does not carry is unresolved', () {
      final VehicleResolution r = resolve(
        <VehicleCandidate>[candidate()],
        brand: 'Yamaha',
      );
      expect(r.status, VehicleResolutionStatus.unresolved);
      expect(r.vehicleId, isNull);
    });

    test('a non-blank model the catalog does not carry is unresolved', () {
      // A substituted token is a different model, not a near miss to be
      // repaired. (Whitespace-joined vs spaced forms of the SAME tokens do
      // match -- see MODEL WHITESPACE -- so this case uses a different
      // displacement number.)
      final VehicleResolution r = resolve(
        <VehicleCandidate>[candidate(model: 'Adventure 390')],
        model: 'Adventure 250',
      );
      expect(r.status, VehicleResolutionStatus.unresolved);
    });

    test('surrounding whitespace is trimmed and case is ignored', () {
      expect(
        resolve(
          <VehicleCandidate>[candidate()],
          brand: 'ktm ',
          model: '  390 duke',
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('a year below the floor is a data integrity failure', () {
      expect(
        resolve(<VehicleCandidate>[candidate()], year: 999).status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
      expect(minSelectableYear, 1000);
    });

    test('a future year is a data integrity failure', () {
      final VehicleResolution r = resolve(
        <VehicleCandidate>[candidate(productionTo: null)],
        year: thisYear + 1,
      );
      expect(r.status, VehicleResolutionStatus.dataIntegrityFailure);
      // Section 3: no other year is tried, so the open-ended record that would
      // have matched the current year does not rescue it.
      expect(r.vehicleId, isNull);
    });

    test('a blank or null variant is read as Standard', () {
      expect(resolver.canonicalVariant(null), standardVariant);
      expect(resolver.canonicalVariant('   '), standardVariant);
      expect(
        resolver
            .resolveVariant(
              requested: null,
              brandModelCandidates: <VehicleCandidate>[candidate()],
            )
            .variant,
        standardVariant,
      );
      expect(
        resolve(<VehicleCandidate>[candidate()], variant: '  ').vehicleId,
        'ktm_390_duke_399',
      );
    });
  });

  // The locked token-order rule. Section 1's normalization is untouched: these
  // cases differ from the INPUT group's only in that the tokens are allowed to
  // arrive in a different order, and in nothing else.
  group('MODEL TOKEN ORDER', () {
    test('a reordered model resolves', () {
      expect(
        resolve(<VehicleCandidate>[candidate()], model: 'Duke 390').vehicleId,
        'ktm_390_duke_399',
      );
      expect(
        resolve(
          <VehicleCandidate>[
            candidate(vehicleId: 'ktm_adventure_390', model: 'Adventure 390'),
          ],
          model: '390 Adventure',
        ).vehicleId,
        'ktm_adventure_390',
      );
    });

    test('a reordered model still ignores case and surrounding space', () {
      // Catalog spelling lower-case, rider's spelling reordered and padded.
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: '390 duke')],
          model: '  Duke 390 ',
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('a whitespace-joined token matches the spaced form, either way', () {
      // Whitespace inside an alphanumeric model name is ignored: the
      // concatenated form carries exactly the same characters in the same
      // order, so it is the same model written without spaces.
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: 'Adventure 390')],
          model: 'Adventure390',
        ).vehicleId,
        'ktm_390_duke_399',
      );
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: 'Adventure390')],
          model: 'Adventure 390',
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('a reordered concatenation matches the same token multiset', () {
      // '390Adventure' is 'Adventure 390' written without spaces in a
      // different token order: the partition check is order-insensitive, so
      // the same generic rule that equates '390duke' with 'Duke 390'
      // equates this pair too. No Duke-specific aliasing is involved.
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: 'Adventure 390')],
          model: '390Adventure',
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('a missing token is unresolved', () {
      expect(
        resolve(<VehicleCandidate>[candidate()], model: 'Duke').status,
        VehicleResolutionStatus.unresolved,
      );
    });

    test('an extra token is unresolved', () {
      expect(
        resolve(<VehicleCandidate>[candidate()], model: '390 Duke R').status,
        VehicleResolutionStatus.unresolved,
      );
      expect(
        resolve(<VehicleCandidate>[candidate()], model: 'Duke 390 GT').status,
        VehicleResolutionStatus.unresolved,
      );
      // Tokens are a multiset rather than a set, so a repeated token is an
      // extra token: dropping it would be removing one.
      expect(
        resolve(<VehicleCandidate>[candidate()], model: '390 390 Duke').status,
        VehicleResolutionStatus.unresolved,
      );
    });

    test('a substituted token is unresolved', () {
      expect(
        resolve(<VehicleCandidate>[candidate()], model: '390 Adventure').status,
        VehicleResolutionStatus.unresolved,
      );
    });
  });

  // Whitespace inside an alphanumeric model name is ignored: the spaced and
  // concatenated forms carry the same characters in the same order. Token
  // order behavior is unchanged -- the concatenated key preserves order, so
  // no new permutations are introduced -- and only whitespace is removed.
  group('MODEL WHITESPACE', () {
    test('"Duke 390" matches "duke390"', () {
      expect(sameModelName('Duke 390', 'duke390'), isTrue);
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: 'Duke 390')],
          model: 'duke390',
        ).vehicleId,
        'ktm_390_duke_399',
      );
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: 'duke390')],
          model: 'Duke 390',
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('"R 15" matches "r15"', () {
      expect(sameModelName('R 15', 'r15'), isTrue);
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: 'R 15')],
          model: 'r15',
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('"Pulsar 150" matches "pulsar150"', () {
      expect(sameModelName('Pulsar 150', 'pulsar150'), isTrue);
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: 'Pulsar 150')],
          model: 'pulsar150',
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('"Apache RTR 200" matches "apachertr200"', () {
      expect(sameModelName('Apache RTR 200', 'apachertr200'), isTrue);
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: 'Apache RTR 200')],
          model: 'apachertr200',
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('"Duke 390" matches "390duke" and "390 Duke" matches "390duke"', () {
      // Concatenated forms are order-insensitive like the tokens: both
      // spaced orders equate both joined orders.
      expect(sameModelName('Duke 390', '390duke'), isTrue);
      expect(sameModelName('390 Duke', '390duke'), isTrue);
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: 'Duke 390')],
          model: '390duke',
        ).vehicleId,
        'ktm_390_duke_399',
      );
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: '390 Duke')],
          model: '390duke',
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('"Duke 390" still matches "390 Duke" via token order', () {
      // The pre-existing order-insensitive behavior is unchanged: this pair
      // matches through the sorted-token key, independent of the new key.
      expect(sameModelName('Duke 390', '390 Duke'), isTrue);
      expect(
        resolve(<VehicleCandidate>[candidate()], model: 'Duke 390').vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('distinct models still do not match', () {
      // Missing, extra, and substituted tokens stay unresolved, whether
      // spaced or concatenated: the concatenation only equates identical
      // character sequences.
      expect(sameModelName('Duke 390', 'Duke'), isFalse);
      expect(sameModelName('Duke 390', 'Duke 390 R'), isFalse);
      expect(sameModelName('Duke 390', 'Duke 391'), isFalse);
      expect(sameModelName('duke390', 'duke391'), isFalse);
      expect(
        resolve(<VehicleCandidate>[candidate()], model: 'Duke').status,
        VehicleResolutionStatus.unresolved,
      );
      expect(
        resolve(<VehicleCandidate>[candidate()], model: 'duke391').status,
        VehicleResolutionStatus.unresolved,
      );
    });

    test('punctuation is ignored for matching', () {
      // T-104 amendment, Oct 2026: case, whitespace, and punctuation are
      // matching noise on the alphanumeric content. The stored spelling is
      // never rewritten -- these assertions pin the comparison only.
      expect(sameModelName('R-15', 'r15'), isTrue);
      expect(sameModelName('R_15', 'r15'), isTrue);
      expect(sameModelName('R-15', 'R 15'), isTrue);
      expect(sameModelName('R_15', 'R 15'), isTrue);
      expect(sameModelName('Duke-390', 'duke390'), isTrue);
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: 'R 15')],
          model: 'R-15',
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('order-insensitivity never merges distinct tokens', () {
      // The partition must consume exactly the same multiset: transposed
      // digits, anagrams, and extra characters are different models, not
      // reorderings. '15 R' follows the same generic rule -- it matches
      // 'r15' only because both carry exactly {15, r}, just as 'R 15' does.
      expect(sameModelName('R 15', 'R 51'), isFalse);
      expect(sameModelName('r15', 'R 51'), isFalse);
      expect(sameModelName('R 15', '1R5'), isFalse);
      expect(sameModelName('Duke 390', 'Keud 390'), isFalse);
      expect(sameModelName('15 R', 'r15'), isTrue);
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: 'R 15')],
          model: 'R 51',
        ).status,
        VehicleResolutionStatus.unresolved,
      );
      expect(
        resolve(
          <VehicleCandidate>[candidate(model: 'R 15')],
          model: '1R5',
        ).status,
        VehicleResolutionStatus.unresolved,
      );
    });
  });

  // T-104 amendment, Oct 2026: natural model input. Punctuation and spacing
  // are matching noise; the alphanumeric token multiset is the model. Every
  // case below pins the comparison only -- stored spellings are never
  // rewritten, and the closed result type gains no `ambiguous` status:
  // normalization collisions surface as dataIntegrityFailure through the
  // existing Section 8 indistinguishable-candidates rule.
  group('MODEL PUNCTUATION', () {
    VehicleCandidate vstrom({
      String vehicleId = 'suzuki_vstrom_sx',
      String model = 'V-Strom SX',
      String? variant = 'standard',
      int? productionFrom = 2023,
      int? productionTo,
      double? engineDisplacement = 249.0,
    }) {
      return VehicleCandidate(
        vehicleId: vehicleId,
        brand: 'Suzuki',
        model: model,
        variant: variant,
        productionFrom: productionFrom,
        productionTo: productionTo,
        engineDisplacement: engineDisplacement,
      );
    }

    VehicleResolution resolveSuzuki(
      List<VehicleCandidate> candidates, {
      String model = 'vstrom sx',
      String? variant = '',
      int year = 2026,
      double? cc,
    }) {
      return resolver.resolve(
        query: VehicleQuery(
          brand: 'suzuki',
          model: model,
          variant: variant,
          selectedYear: year,
          selectedDisplacement: cc,
        ),
        candidates: candidates,
        currentYear: thisYear,
      );
    }

    test('the reported failure now resolves', () {
      // Exact reproduction: catalog `V-Strom SX`, rider `vstrom sx`.
      expect(sameModelName('V-Strom SX', 'vstrom sx'), isTrue);
      expect(
        resolveSuzuki(<VehicleCandidate>[vstrom()]).vehicleId,
        'suzuki_vstrom_sx',
      );
    });

    test('spaced, joined, and repunctuated spellings resolve alike', () {
      for (final String input in <String>[
        'v strom sx',
        'V Strom SX',
        'V-StromSX',
        'V_Strom-SX',
        'SX Strom V',
        'sx v-strom',
      ]) {
        expect(sameModelName('V-Strom SX', input), isTrue, reason: input);
        expect(
          resolveSuzuki(<VehicleCandidate>[vstrom()], model: input).vehicleId,
          'suzuki_vstrom_sx',
          reason: input,
        );
      }
    });

    test('hyphenated sport models match their spaced input', () {
      expect(sameModelName('GSX-R1000', 'gsx r1000'), isTrue);
      expect(sameModelName('GSX-R1000', 'gsxr1000'), isTrue);
      expect(sameModelName('GSX_R1000', 'GSX R1000'), isTrue);
      expect(
        resolver
            .resolve(
              query: VehicleQuery(
                brand: 'suzuki',
                model: 'gsx r1000',
                selectedYear: 2024,
              ),
              candidates: <VehicleCandidate>[
                vstrom(
                  vehicleId: 'suzuki_gsx_r1000',
                  model: 'GSX-R1000',
                  productionFrom: 2020,
                ),
              ],
              currentYear: thisYear,
            )
            .vehicleId,
        'suzuki_gsx_r1000',
      );
    });

    test('case and repeated whitespace stay noise', () {
      expect(sameModelName('V-Strom SX', '  V  STROM   sx '), isTrue);
      expect(
        resolveSuzuki(
          <VehicleCandidate>[vstrom()],
          model: '  V  STROM   sx ',
        ).vehicleId,
        'suzuki_vstrom_sx',
      );
      expect(sameModelName('Apache RTR 200', '  apache   rtr 200 '), isTrue);
    });

    test('a model with no alphanumeric content matches nothing', () {
      expect(sameModelName('-', '_'), isFalse);
      expect(sameModelName('-', '-'), isFalse);
      expect(
        resolveSuzuki(<VehicleCandidate>[vstrom()], model: '-').status,
        VehicleResolutionStatus.unresolved,
      );
    });

    test('distinct punctuated models still do not match', () {
      expect(sameModelName('V-Strom SX', 'V-Strom SX S'), isFalse);
      expect(sameModelName('V-Strom SX', 'V-Strom'), isFalse);
      expect(sameModelName('V-Strom SX', 'V-Strom SF'), isFalse);
      expect(sameModelName('GSX-R1000', 'GSX-R750'), isFalse);
      expect(sameModelName('R 15', 'R 51'), isFalse);
      expect(sameModelName('R 15', '1R5'), isFalse);
      expect(
        resolveSuzuki(
          <VehicleCandidate>[vstrom()],
          model: 'V-Strom SF',
        ).status,
        VehicleResolutionStatus.unresolved,
      );
    });

    test('normalization collisions are a data integrity failure', () {
      // Two catalog rows that normalize identically and both cover the year
      // are genuinely indistinguishable: the closed result type has no
      // `ambiguous`, so the existing Section 8 rule answers, and no
      // candidate is picked arbitrarily.
      final VehicleResolution r = resolveSuzuki(<VehicleCandidate>[
        vstrom(),
        vstrom(vehicleId: 'suzuki_vstrom_sx_alt', model: 'V Strom SX'),
      ]);
      expect(r.status, VehicleResolutionStatus.dataIntegrityFailure);
      expect(r.vehicleId, isNull);
    });

    test('the defined tie-break still decides normalized collisions', () {
      // Exactly one colliding row starts in the selected year: Section 8's
      // one tie-break fires deterministically on catalog data, unchanged by
      // the amendment.
      final VehicleResolution r = resolveSuzuki(
        <VehicleCandidate>[
          vstrom(productionFrom: 2023),
          vstrom(
            vehicleId: 'suzuki_vstrom_sx_alt',
            model: 'V Strom SX',
            productionFrom: 2026,
          ),
        ],
        model: 'vstrom sx',
        year: 2026,
      );
      expect(r.vehicleId, 'suzuki_vstrom_sx_alt');
    });

    test('year eligibility still filters punctuated models', () {
      expect(
        resolveSuzuki(<VehicleCandidate>[vstrom()], year: 2020).status,
        VehicleResolutionStatus.unresolved,
      );
      expect(
        resolveSuzuki(
          <VehicleCandidate>[vstrom(productionTo: 2024)],
          year: 2026,
        ).status,
        VehicleResolutionStatus.unresolved,
      );
    });

    test('variant and displacement eligibility still filter', () {
      // A requested variant that exists nowhere falls back to Standard and
      // still resolves; the fallback rule is untouched.
      expect(
        resolveSuzuki(
          <VehicleCandidate>[vstrom()],
          variant: 'ABS',
        ).vehicleId,
        'suzuki_vstrom_sx',
      );
      // A matching displacement resolves; a well-formed but ungrouped one
      // is a data integrity failure per Section 7.
      expect(
        resolveSuzuki(<VehicleCandidate>[vstrom()], cc: 249.0).vehicleId,
        'suzuki_vstrom_sx',
      );
      expect(
        resolveSuzuki(<VehicleCandidate>[vstrom()], cc: 250.5).status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
    });
  });

  group('VARIANT', () {
    test('an existing Standard variant resolves', () {
      expect(
        resolve(
          <VehicleCandidate>[candidate()],
          variant: 'Standard',
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('an existing non-Standard variant resolves', () {
      final VehicleResolution r = resolve(
        <VehicleCandidate>[
          candidate(),
          candidate(vehicleId: 'ktm_390_duke_r', variant: 'R'),
        ],
        variant: 'r',
      );
      expect(r.vehicleId, 'ktm_390_duke_r');
    });

    test('a variant absent for the brand and model falls back to Standard', () {
      final VariantResolution v = resolver.resolveVariant(
        requested: 'Touring',
        brandModelCandidates: <VehicleCandidate>[candidate()],
      );
      expect(v.variant, standardVariant);
      expect(v.requestedVariant, 'Touring');
      expect(v.fellBackToStandard, isTrue);
    });

    test('a fallback to an applicable Standard row keeps resolving', () {
      expect(
        resolve(<VehicleCandidate>[candidate()], variant: 'Touring').vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('a fallback Standard unavailable for the year is unresolved', () {
      final VehicleResolution r = resolve(
        <VehicleCandidate>[candidate(productionFrom: 2025)],
        variant: 'Touring',
        year: 2024,
      );
      expect(r.status, VehicleResolutionStatus.unresolved);
    });

    test('a fallback with no Standard row at all is unresolved', () {
      final VehicleResolution r = resolve(
        <VehicleCandidate>[
          candidate(vehicleId: 'ktm_390_duke_r', variant: 'R'),
        ],
        variant: 'Touring',
      );
      expect(r.status, VehicleResolutionStatus.unresolved);
      // Never the named variant that happens to be present.
      expect(r.vehicleId, isNull);
    });
    test('a variant that exists but not for the year is unresolved', () {
      // Section 2's sharpest line: the variant exists for this brand and model,
      // so there is no fallback -- it is unresolved, and Standard is not tried.
      final VehicleResolution r = resolve(
        <VehicleCandidate>[
          candidate(),
          candidate(
            vehicleId: 'ktm_390_duke_r',
            variant: 'R',
            productionFrom: 2025,
          ),
        ],
        variant: 'R',
        year: 2024,
      );
      expect(r.status, VehicleResolutionStatus.unresolved);
      expect(r.vehicleId, isNull);
    });

    test('requestedVariant is null when no fallback fired', () {
      expect(
        resolver
            .resolveVariant(
              requested: 'Standard',
              brandModelCandidates: <VehicleCandidate>[candidate()],
            )
            .requestedVariant,
        isNull,
      );
      expect(
        resolver
            .resolveVariant(
              requested: 'r',
              brandModelCandidates: <VehicleCandidate>[
                candidate(variant: 'R'),
              ],
            )
            .requestedVariant,
        isNull,
      );
    });

    test('the canonical variant is the catalog spelling', () {
      final VariantResolution v = resolver.resolveVariant(
        requested: 'gt',
        brandModelCandidates: <VehicleCandidate>[candidate(variant: 'GT')],
      );
      expect(v.variant, 'GT');
      expect(v.requestedVariant, isNull);
      // A catalog row naming no variant is a Standard row.
      expect(resolver.canonicalVariant(null), standardVariant);
      expect(
        resolve(<VehicleCandidate>[candidate(variant: null)]).vehicleId,
        'ktm_390_duke_399',
      );
    });
  });

  group('PRODUCTION', () {
    test('productionFrom is inclusive', () {
      expect(
        resolve(
          <VehicleCandidate>[candidate(productionFrom: 2024)],
          year: 2024,
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('productionTo is inclusive', () {
      expect(
        resolve(
          <VehicleCandidate>[
            candidate(productionFrom: 2020, productionTo: 2024),
          ],
          year: 2024,
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('a null productionTo is open-ended', () {
      expect(
        resolve(
          <VehicleCandidate>[
            candidate(productionFrom: 2020, productionTo: null),
          ],
          year: thisYear,
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('a missing productionFrom excludes the record', () {
      // Only reachable through a fixture: the Drift column is NOT NULL.
      final VehicleResolution r = resolve(
        <VehicleCandidate>[candidate(productionFrom: null)],
      );
      expect(r.status, VehicleResolutionStatus.dataIntegrityFailure);
    });

    test('an out-of-range productionFrom excludes the record', () {
      expect(
        resolve(
          <VehicleCandidate>[candidate(productionFrom: thisYear + 5)],
        ).status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
      expect(
        resolve(<VehicleCandidate>[candidate(productionFrom: 999)]).status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
    });
    test('a future productionTo excludes the record', () {
      expect(
        resolve(
          <VehicleCandidate>[candidate(productionTo: thisYear + 1)],
        ).status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
    });

    test('productionTo before productionFrom excludes the record', () {
      expect(
        resolve(
          <VehicleCandidate>[
            candidate(productionFrom: 2024, productionTo: 2020),
          ],
          year: 2024,
        ).status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
    });

    test('a mixed set keeps the valid record and ignores the rest', () {
      final VehicleResolution r = resolve(
        <VehicleCandidate>[
          candidate(vehicleId: 'ktm_broken', productionTo: thisYear + 3),
          candidate(vehicleId: 'ktm_sound', productionFrom: 2020),
        ],
        year: 2024,
      );
      expect(r.vehicleId, 'ktm_sound');
    });

    test('sound boundaries that miss the year are unresolved, not dIF', () {
      // No year fallback: the 2020-2023 record is not stretched to 2024.
      final VehicleResolution r = resolve(
        <VehicleCandidate>[
          candidate(productionFrom: 2020, productionTo: 2023),
        ],
        year: 2024,
      );
      expect(r.status, VehicleResolutionStatus.unresolved);
    });
  });

  group('DISPLACEMENT', () {
    test('one group is offered without "I don\'t know"', () {
      final List<DisplacementGroup> groups = groupsFor(<VehicleCandidate>[
        candidate(engineDisplacement: 398.63),
        candidate(vehicleId: 'ktm_b', engineDisplacement: 399.0),
      ]);
      expect(groups, hasLength(1));
      expect(resolver.offerDontKnow(groups), isFalse);
    });

    test('two groups are both offered, with "I don\'t know"', () {
      final List<DisplacementGroup> groups = groupsFor(<VehicleCandidate>[
        candidate(engineDisplacement: 199.5),
        candidate(vehicleId: 'ktm_b', engineDisplacement: 398.63),
      ]);
      expect(groups, hasLength(2));
      expect(groups.first.representative, 199.5);
      expect(groups.last.representative, 398.63);
      expect(resolver.offerDontKnow(groups), isTrue);
    });

    test('exactly 1 cc apart stays one group', () {
      // 399.63 - 398.63 is 1.0000000000000568 in binary floating point, which
      // is why the comparison carries an epsilon rather than a bare <=.
      final List<DisplacementGroup> groups = groupsFor(<VehicleCandidate>[
        candidate(engineDisplacement: 398.63),
        candidate(vehicleId: 'ktm_b', engineDisplacement: 399.63),
      ]);
      expect(groups, hasLength(1));
      expect(groups.single.values, <double>[398.63, 399.63]);
      expect(displacementToleranceCc, 1.0);
    });

    test('a gap wider than 1 cc breaks the group', () {
      final List<DisplacementGroup> groups = groupsFor(<VehicleCandidate>[
        candidate(engineDisplacement: 398.63),
        candidate(vehicleId: 'ktm_b', engineDisplacement: 400.0),
      ]);
      expect(groups, hasLength(2));
    });

    test('grouping is transitive across a 1.5 cc span', () {
      final List<DisplacementGroup> groups = groupsFor(<VehicleCandidate>[
        candidate(engineDisplacement: 398.0),
        candidate(vehicleId: 'ktm_b', engineDisplacement: 398.9),
        candidate(vehicleId: 'ktm_c', engineDisplacement: 399.5),
      ]);
      expect(groups, hasLength(1));
      expect(groups.single.values, <double>[398.0, 398.9, 399.5]);
    });
    test('the representative is the value on the most records', () {
      final List<DisplacementGroup> groups = groupsFor(<VehicleCandidate>[
        candidate(engineDisplacement: 398.0),
        candidate(vehicleId: 'ktm_b', engineDisplacement: 398.5),
        candidate(vehicleId: 'ktm_c', engineDisplacement: 398.5),
      ]);
      expect(groups.single.representative, 398.5);
    });

    test('a frequency tie keeps the lowest value', () {
      final List<DisplacementGroup> groups = groupsFor(<VehicleCandidate>[
        candidate(engineDisplacement: 398.5),
        candidate(vehicleId: 'ktm_b', engineDisplacement: 398.0),
      ]);
      expect(groups.single.representative, 398.0);
    });

    test('a duplicated value is shown once', () {
      final List<DisplacementGroup> groups = groupsFor(<VehicleCandidate>[
        candidate(engineDisplacement: 398.63),
        candidate(vehicleId: 'ktm_b', engineDisplacement: 398.63),
      ]);
      expect(groups.single.values, <double>[398.63]);
    });

    test('selecting a group keeps every underlying record a candidate', () {
      // The selection is 398.63 exactly, and the record that wins is the
      // 399.5 one -- both are in the group, and the defined tie-break decides.
      final VehicleResolution r = resolve(
        <VehicleCandidate>[
          candidate(vehicleId: 'ktm_exact', engineDisplacement: 398.63),
          candidate(
            vehicleId: 'ktm_other',
            engineDisplacement: 399.5,
            productionFrom: 2024,
          ),
        ],
        year: 2024,
        cc: 398.63,
      );
      expect(r.vehicleId, 'ktm_other');
    });

    test('a selected displacement excludes the other groups', () {
      final VehicleResolution r = resolve(
        <VehicleCandidate>[
          candidate(vehicleId: 'ktm_390', engineDisplacement: 398.63),
          candidate(vehicleId: 'ktm_200', engineDisplacement: 199.5),
        ],
        cc: 199.5,
      );
      expect(r.vehicleId, 'ktm_200');
    });
    test('several records within 1 cc are not narrowed to the closest', () {
      final VehicleResolution r = resolve(
        <VehicleCandidate>[
          candidate(vehicleId: 'ktm_exact', engineDisplacement: 398.63),
          candidate(vehicleId: 'ktm_near', engineDisplacement: 399.5),
        ],
        cc: 398.63,
      );
      expect(r.status, VehicleResolutionStatus.dataIntegrityFailure);
      expect(r.vehicleId, isNull);
    });

    test('a malformed selected displacement is a data integrity failure', () {
      for (final double bad in <double>[0, -1, double.nan]) {
        expect(
          resolve(<VehicleCandidate>[candidate()], cc: bad).status,
          VehicleResolutionStatus.dataIntegrityFailure,
          reason: 'selected displacement $bad',
        );
      }
    });

    test('a valid but unavailable displacement is a dIF', () {
      // Section 7: not the closest group, not a new group, not unresolved.
      final VehicleResolution r = resolve(
        <VehicleCandidate>[candidate(engineDisplacement: 398.63)],
        cc: 250.0,
      );
      expect(r.status, VehicleResolutionStatus.dataIntegrityFailure);
    });

    test('a near-miss selected displacement follows group membership', () {
      // The +/-1 cc tolerance builds the groups; it is not a distance test
      // applied to the selection. 398.0 is 0.63 cc from the only catalog
      // value, so a literal-distance rule would accept it -- but no group
      // carries it, so it is not one of the options the catalog offered, and
      // Section 7 makes that a dIF rather than a nearest match.
      expect(
        resolve(
          <VehicleCandidate>[candidate(engineDisplacement: 398.63)],
          cc: 398.0,
        ).status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
      // The same number, this time offered by the catalog, resolves. What
      // decides is membership, not the distance.
      expect(
        resolve(
          <VehicleCandidate>[candidate(engineDisplacement: 398.0)],
          cc: 398.0,
        ).vehicleId,
        'ktm_390_duke_399',
      );
      // And membership is the whole group, not just its representative: 399.63
      // groups with 398.63 and loses the frequency tie, yet is still an option.
      final List<DisplacementGroup> groups = groupsFor(<VehicleCandidate>[
        candidate(engineDisplacement: 398.63),
        candidate(vehicleId: 'ktm_b', engineDisplacement: 399.63),
      ]);
      expect(groups.single.representative, 398.63);
      expect(groups.single.contains(399.63), isTrue);
      expect(groups.single.contains(398.0), isFalse);
    });

    test('"I don\'t know" omits displacement filtering entirely', () {
      // The record's own displacement is unusable, which Section 5 says does
      // not by itself invalidate the record.
      expect(
        resolve(
          <VehicleCandidate>[candidate(engineDisplacement: 0)],
          cc: null,
        ).vehicleId,
        'ktm_390_duke_399',
      );
      // And with two real groups, nothing is chosen on the rider's behalf.
      expect(
        resolve(<VehicleCandidate>[
          candidate(vehicleId: 'ktm_390', engineDisplacement: 398.63),
          candidate(vehicleId: 'ktm_200', engineDisplacement: 199.5),
        ], cc: null).status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
    });
    test('no valid catalog displacement means no displacement step', () {
      expect(
        groupsFor(<VehicleCandidate>[candidate(engineDisplacement: null)]),
        isEmpty,
      );
      expect(
        resolve(
          <VehicleCandidate>[candidate(engineDisplacement: null)],
        ).vehicleId,
        'ktm_390_duke_399',
      );
    });

    test('unusable catalog displacements are left out of the groups', () {
      final List<DisplacementGroup> groups = groupsFor(<VehicleCandidate>[
        candidate(vehicleId: 'ktm_zero', engineDisplacement: 0),
        candidate(vehicleId: 'ktm_negative', engineDisplacement: -398.63),
        candidate(vehicleId: 'ktm_null', engineDisplacement: null),
        candidate(vehicleId: 'ktm_good', engineDisplacement: 398.63),
      ]);
      expect(groups, hasLength(1));
      expect(groups.single.values, <double>[398.63]);
    });

    test('no applicable record means no displacement step', () {
      expect(
        groupsFor(<VehicleCandidate>[
          candidate(productionFrom: 2025),
        ], year: 2024),
        isEmpty,
      );
    });
  });

  group('FINAL RESOLUTION', () {
    test('exactly one candidate resolves, and carries only the id', () {
      final VehicleResolution r = resolve(<VehicleCandidate>[candidate()]);
      expect(r.status, VehicleResolutionStatus.resolved);
      expect(r.vehicleId, 'ktm_390_duke_399');
      expect(r.isResolved, isTrue);
      expect(r.isUnresolved, isFalse);
      expect(r.isDataIntegrityFailure, isFalse);
    });

    test('the record starting in the selected year wins', () {
      final VehicleResolution r = resolve(
        <VehicleCandidate>[
          candidate(vehicleId: 'ktm_old', productionFrom: 2020),
          candidate(vehicleId: 'ktm_new', productionFrom: 2024),
        ],
        year: 2024,
      );
      expect(r.vehicleId, 'ktm_new');
    });

    test('genuinely indistinguishable candidates are a dIF', () {
      final VehicleResolution r = resolve(<VehicleCandidate>[
        candidate(vehicleId: 'ktm_a'),
        candidate(vehicleId: 'ktm_b'),
      ]);
      expect(r.status, VehicleResolutionStatus.dataIntegrityFailure);
      expect(r.vehicleId, isNull);
    });

    test('two records both starting in the selected year are a dIF', () {
      // The tie-break is the only one there is; it does not cascade into
      // something arbitrary when it fails to separate them.
      final VehicleResolution r = resolve(
        <VehicleCandidate>[
          candidate(vehicleId: 'ktm_a', productionFrom: 2024),
          candidate(vehicleId: 'ktm_b', productionFrom: 2024),
        ],
        year: 2024,
      );
      expect(r.status, VehicleResolutionStatus.dataIntegrityFailure);
    });

    test('a later productionFrom is not preferred for being later', () {
      // Both records cover 2024 and neither starts in it, so the one tie-break
      // there is does not apply. There is no "greatest productionFrom at or
      // below the selected year" ranking rule, so these stay indistinguishable
      // instead of the 2022 record winning on recency.
      final List<VehicleCandidate> both = <VehicleCandidate>[
        candidate(vehicleId: 'ktm_2020', productionFrom: 2020),
        candidate(vehicleId: 'ktm_2022', productionFrom: 2022),
      ];
      final VehicleResolution r = resolve(both, year: 2024);
      expect(r.status, VehicleResolutionStatus.dataIntegrityFailure);
      expect(r.vehicleId, isNull);
      // Neither order changes it.
      expect(
        resolve(both.reversed.toList(), year: 2024).status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
    });

    test('a year no record covers is never satisfied by a nearby year', () {
      final VehicleResolution r = resolve(
        <VehicleCandidate>[
          candidate(vehicleId: 'ktm_2023', productionTo: 2023),
          candidate(vehicleId: 'ktm_2025', productionFrom: 2025),
        ],
        year: 2024,
      );
      expect(r.status, VehicleResolutionStatus.unresolved);
    });

    test('vehicleId ordering never breaks a tie', () {
      final List<VehicleCandidate> both = <VehicleCandidate>[
        candidate(vehicleId: 'aaa_first_alphabetically'),
        candidate(vehicleId: 'zzz_last_alphabetically'),
      ];
      expect(
        resolve(both).status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
      expect(
        resolve(both.reversed.toList()).status,
        VehicleResolutionStatus.dataIntegrityFailure,
      );
    });

    test('insertion order never breaks a tie', () {
      final VehicleCandidate a = candidate(vehicleId: 'ktm_a');
      final VehicleCandidate b = candidate(vehicleId: 'ktm_b');
      // The same two records in both orders, and neither order produces a
      // winner. Nothing here reads the list positionally.
      expect(
        resolve(<VehicleCandidate>[a, b]).vehicleId,
        resolve(<VehicleCandidate>[b, a]).vehicleId,
      );
      expect(resolve(<VehicleCandidate>[a, b]).vehicleId, isNull);
    });

    test('provenance cannot be consulted, because it is not visible', () {
      // Section 8 forbids resolving by lastVerified. VehicleCandidate does not
      // carry lastVerified, generation, status, verificationStatus or source --
      // VehiclesRepository drops them in its mapping -- so the prohibition is
      // structural. Two records that differ only in provenance are, to the
      // resolver, the same record twice: a dIF.
      final VehicleResolution r = resolve(<VehicleCandidate>[
        candidate(vehicleId: 'ktm_verified_recently'),
        candidate(vehicleId: 'ktm_verified_long_ago'),
      ]);
      expect(r.status, VehicleResolutionStatus.dataIntegrityFailure);
    });
  });
}
