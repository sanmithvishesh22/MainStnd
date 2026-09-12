// T-206 — structured OCR suggestions for fuel logging.
//
// Pure Dart: no Flutter, no Firebase, no ML Kit, no database. This is the
// contract the recognition/parser layer PRODUCES and the (teammate-owned)
// fill-up form CONSUMES. OCR never writes the database (D206-46): it only
// yields these suggestions, which the rider confirms or edits before the
// existing FillUpRepository save path runs.
//
// Every field here is optional. Any single field may be absent — below the
// confidence threshold (D206-4/5), an impossible value (D206-25), or simply
// not present on the photo — and all three photo types are optional (D206-30).

/// The confidence at or above which a recognized field is eligible to become a
/// suggestion; below it the field is left empty for manual entry
/// (D206-4/5/6). One constant, referenced everywhere — no scattered magic
/// numbers.
const double kOcrConfidenceThreshold = 0.70;

/// Whether a reading with [confidence] may become a suggestion (D206-4/5/6).
///
/// A *reported* confidence must be at or above [kOcrConfidenceThreshold]. A
/// null confidence means the recognizer reported none — Google ML Kit's
/// on-device Latin recognizer frequently does — and is admitted as-is rather
/// than being fabricated into a score. Absence of a confidence is not evidence
/// of a bad read, and rejecting it would discard every line from a recognizer
/// that emits no per-line confidence, i.e. all OCR on a real device.
///
/// Unknown confidence is therefore carried through as null, never as 1.0: the
/// downstream form can tell "read at 0.93" apart from "read, score unknown",
/// and the existing nullable FillUp.ocrConfidence column stores exactly that.
bool isConfidenceEligible(double? confidence) =>
    confidence == null || confidence >= kOcrConfidenceThreshold;

/// Whether [candidate] is a stronger confidence signal than [current]: a
/// reported confidence beats an unreported one, and a higher reported
/// confidence beats a lower one.
///
/// Equal signals (including two unknowns) are deliberately NOT stronger, so
/// callers keep their incumbent reading and selection stays deterministic.
bool isStrongerConfidence(double? candidate, double? current) {
  if (candidate == null) return false;
  if (current == null) return true;
  return candidate > current;
}

/// Which physical thing was photographed. A photo is parsed ONLY by the parser
/// for its selected type (D206-48); we never run every parser on every image.
enum FuelPhotoType { receipt, pumpMeter, odometer }

/// Coarse fuel-gauge buckets. Deliberately imprecise (D206-15/20): a needle or
/// bar read from a photo cannot justify finer precision, so we never claim it.
enum FuelGaugeLevel {
  empty,
  quarter,
  half,
  threeQuarter,
  full;

  /// The coarse percentage this bucket represents (0/25/50/75/100).
  int get percent => switch (this) {
        FuelGaugeLevel.empty => 0,
        FuelGaugeLevel.quarter => 25,
        FuelGaugeLevel.half => 50,
        FuelGaugeLevel.threeQuarter => 75,
        FuelGaugeLevel.full => 100,
      };
}

/// A single recognized value plus the confidence it was recognized with and
/// the photo type it came from. [value] is already normalized (D206-18) and
/// has passed both the impossible-value gate (D206-25) and the confidence
/// threshold (D206-4) by the time it lives here.
class FieldSuggestion<T> {
  const FieldSuggestion({
    required this.value,
    required this.confidence,
    required this.source,
    this.wasAutoCorrected = false,
  });

  final T value;

  /// The recognizer's reported confidence, or null when it reported none. Null
  /// means "unknown", never "certain" — see [isConfidenceEligible].
  final double? confidence;

  final FuelPhotoType source;

  /// True when the OCR correction layer changed a token to reach [value]
  /// (e.g. "1O00" -> 1000, D206-10/21). Load-bearing for correction tracking:
  /// a rider who *accepts* an auto-corrected value must NOT be recorded as
  /// having manually corrected it (D206-39).
  final bool wasAutoCorrected;

  @override
  String toString() =>
      'FieldSuggestion($value, conf=$confidence, ${source.name}'
      '${wasAutoCorrected ? ', autoCorrected' : ''})';
}

/// A non-blocking advisory. Mismatches and future dates are warnings, never
/// hard stops (D206-17/24): a normal fuel entry must always remain saveable.
class OcrWarning {
  const OcrWarning(this.code, this.message);
  final OcrWarningCode code;
  final String message;

  @override
  String toString() => '${code.name}: $message';
}

enum OcrWarningCode { pumpMathMismatch, crossPhotoMismatch, futureDate }

/// The structured result of parsing one photo, or (after [mergeAndCheck]) of
/// combining several. See file header for the optionality rules.
class FuelOcrSuggestions {
  const FuelOcrSuggestions({
    this.litres,
    this.cost,
    this.pricePerLitre,
    this.date,
    this.odometerKm,
    this.fuelGauge,
    this.tankFullSuggestion,
    this.warnings = const [],
    this.rawTextByType = const {},
  });

  /// Fallback result (D206-27/31): OCR produced nothing usable, so the form
  /// opens as plain manual entry with no error state.
  static const FuelOcrSuggestions empty = FuelOcrSuggestions();

  final FieldSuggestion<double>? litres;
  final FieldSuggestion<double>? cost;
  final FieldSuggestion<double>? pricePerLitre;

  /// OCR-recognized date only. Final date selection (OCR vs photo metadata vs
  /// empty) is done by [resolveFillUpDate] — this field never folds in
  /// metadata (D206-7/8/9/23).
  final FieldSuggestion<DateTime>? date;

  final FieldSuggestion<int>? odometerKm;
  final FieldSuggestion<FuelGaugeLevel>? fuelGauge;

  /// Tank-full hint derived from the gauge. This is a SUGGESTION only and must
  /// never auto-write FillUp.isFullTank — the rider confirms tank state
  /// (D206-15). Null when no gauge was read.
  final bool? tankFullSuggestion;

  final List<OcrWarning> warnings;

  /// Raw recognizer text per photo type, for the existing
  /// odometerOcrRawText / pumpMeterOcrRawText model fields and for debugging
  /// (D206-28). Not for display.
  final Map<FuelPhotoType, String> rawTextByType;

  /// True when no field was recognized — the signal the form uses to fall back
  /// to manual entry.
  bool get isEmpty =>
      litres == null &&
      cost == null &&
      pricePerLitre == null &&
      date == null &&
      odometerKm == null &&
      fuelGauge == null;
}
