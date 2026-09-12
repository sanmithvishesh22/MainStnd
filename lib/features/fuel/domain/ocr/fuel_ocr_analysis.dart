// T-206 — cross-photo analysis over parsed suggestions.
//
// Pure Dart. Three concerns, all advisory-only — none of these ever rewrites a
// recognized value, and none blocks a save (D206-17/24):
//   1. mergeAndCheck   — combine per-photo suggestions, flag inconsistencies.
//   2. resolveFillUpDate — pick the fill-up date (OCR > metadata > none).
//   3. computeCorrections — decide what the rider actually corrected.

import 'ocr_suggestions.dart';

/// Pump self-consistency and cross-photo agreement tolerance (D206-19): a
/// reading within 2% is treated as consistent.
const double kPumpConsistencyTolerance = 0.02;

/// Combine the suggestions parsed from each photo (D206-16). For each field the
/// highest-confidence reading wins; disagreements between photos become
/// warnings, never silent corrections (D206-17).
FuelOcrSuggestions mergeAndCheck(List<FuelOcrSuggestions> perPhoto) {
  if (perPhoto.isEmpty) return FuelOcrSuggestions.empty;

  final litres = _best(perPhoto.map((p) => p.litres));
  final cost = _best(perPhoto.map((p) => p.cost));
  final pricePerLitre = _best(perPhoto.map((p) => p.pricePerLitre));
  final odometerKm = _best(perPhoto.map((p) => p.odometerKm));
  final fuelGauge = _best(perPhoto.map((p) => p.fuelGauge));
  final date = _best(perPhoto.map((p) => p.date));

  final warnings = <OcrWarning>[
    ...perPhoto.expand((p) => p.warnings),
  ];

  // The same physical quantity read from two different photos should agree
  // (receipt litres vs pump volume; receipt cost vs pump total) — D206-16.
  _warnCrossMismatch(perPhoto.map((p) => p.litres), 'litres', warnings);
  _warnCrossMismatch(perPhoto.map((p) => p.cost), 'cost', warnings);

  // Pump math: volume x price/L should be within 2% of the total (D206-19).
  // Checked PER PHOTO against that photo's own pump-meter readings — never
  // against the merged values, which could pair a receipt's litres with a
  // pump's price/L and "discover" a mismatch neither photo actually shows.
  for (final photo in perPhoto) {
    _warnPumpSelfConsistency(photo, warnings);
  }

  final rawTextByType = <FuelPhotoType, String>{};
  for (final p in perPhoto) {
    rawTextByType.addAll(p.rawTextByType);
  }

  return FuelOcrSuggestions(
    litres: litres,
    cost: cost,
    pricePerLitre: pricePerLitre,
    odometerKm: odometerKm,
    fuelGauge: fuelGauge,
    date: date,
    tankFullSuggestion:
        fuelGauge == null ? null : fuelGauge.value == FuelGaugeLevel.full,
    warnings: warnings,
    rawTextByType: rawTextByType,
  );
}

FieldSuggestion<T>? _best<T>(Iterable<FieldSuggestion<T>?> candidates) {
  FieldSuggestion<T>? best;
  for (final c in candidates) {
    if (c == null) continue;
    if (best == null || isStrongerConfidence(c.confidence, best.confidence)) {
      best = c;
    }
  }
  return best;
}

/// Pump-meter self-consistency (D206-19): a single pump photo's own
/// volume x price/L should be within [kPumpConsistencyTolerance] of its own
/// total.
///
/// All three readings must be sourced from the pump meter. A photo that only
/// yielded some of them is skipped — an incomplete pump read is not evidence of
/// an inconsistent pump. Advisory only: it never rewrites a value and never
/// blocks a save (D206-17).
void _warnPumpSelfConsistency(
  FuelOcrSuggestions photo,
  List<OcrWarning> out,
) {
  final litres = _pumpReading(photo.litres);
  final pricePerLitre = _pumpReading(photo.pricePerLitre);
  final total = _pumpReading(photo.cost);
  if (litres == null || pricePerLitre == null || total == null) return;
  if (total <= 0) return;

  final expected = litres * pricePerLitre;
  if ((expected - total).abs() / total > kPumpConsistencyTolerance) {
    out.add(OcrWarning(
      OcrWarningCode.pumpMathMismatch,
      'volume x price/L (${expected.toStringAsFixed(2)}) differs from total '
      '(${total.toStringAsFixed(2)}) by more than '
      '${(kPumpConsistencyTolerance * 100).toStringAsFixed(0)}%',
    ));
  }
}

/// The value of a reading only when it came from the pump meter itself.
double? _pumpReading(FieldSuggestion<double>? reading) =>
    reading != null && reading.source == FuelPhotoType.pumpMeter
        ? reading.value
        : null;

void _warnCrossMismatch(
  Iterable<FieldSuggestion<double>?> candidates,
  String field,
  List<OcrWarning> out,
) {
  final values = candidates
      .whereType<FieldSuggestion<double>>()
      .map((s) => s.value)
      .toList();
  if (values.length < 2) return;
  final lo = values.reduce((a, b) => a < b ? a : b);
  final hi = values.reduce((a, b) => a > b ? a : b);
  if (lo <= 0) return;
  if ((hi - lo) / lo > kPumpConsistencyTolerance) {
    out.add(OcrWarning(
      OcrWarningCode.crossPhotoMismatch,
      '$field differs across photos: $lo vs $hi',
    ));
  }
}

/// The resolved fill-up date and any advisory warnings about it.
class ResolvedDate {
  const ResolvedDate(this.date, this.warnings);
  final DateTime? date;
  final List<OcrWarning> warnings;
}

/// Choose the fill-up date: recognized OCR date wins over photo metadata, which
/// wins over nothing (D206-7/8/9). [ocrDate] is already threshold-filtered by
/// the parser, so its mere presence means it was confidently read. A future
/// date is flagged but still returned — warn, don't reject (D206-24).
ResolvedDate resolveFillUpDate({
  FieldSuggestion<DateTime>? ocrDate,
  DateTime? metadataDate,
  DateTime? now,
}) {
  final chosen = ocrDate?.value ?? metadataDate;
  final warnings = <OcrWarning>[];
  if (chosen != null) {
    final today = now ?? DateTime.now();
    final d = DateTime(chosen.year, chosen.month, chosen.day);
    final t = DateTime(today.year, today.month, today.day);
    if (d.isAfter(t)) {
      warnings.add(const OcrWarning(
        OcrWarningCode.futureDate,
        'Recognized date is in the future',
      ));
    }
  }
  return ResolvedDate(chosen, warnings);
}

/// What the rider actually changed, for the existing wasManuallyCorrected /
/// correctedFields model fields (D206-37..40).
class CorrectionResult {
  const CorrectionResult({
    required this.wasManuallyCorrected,
    required this.correctedFields,
  });
  final bool wasManuallyCorrected;
  final List<String> correctedFields;
}

/// A field counts as rider-corrected only if OCR actually supplied a value
/// ([suggested] non-null) AND the rider's final value differs from it:
///  - OCR value edited by rider           -> corrected      (D206-37)
///  - OCR value accepted unchanged         -> not corrected  (D206-38)
///  - OCR auto-corrected token, then kept  -> not corrected  (D206-39,
///    because [suggested] already holds the post-correction value)
///  - OCR gave nothing, rider typed a value-> not corrected  (D206-40)
///
/// The rider's final value is always authoritative; this only records, it never
/// overrides (D206-49). Number equality is `==`, so 1000 (int) and 1000.0
/// (double) compare equal and don't register as a change.
CorrectionResult computeCorrections({
  required Map<String, Object?> suggested,
  required Map<String, Object?> finalValues,
}) {
  final corrected = <String>[];
  finalValues.forEach((field, finalValue) {
    final s = suggested[field];
    if (s != null && finalValue != s) corrected.add(field);
  });
  corrected.sort();
  return CorrectionResult(
    wasManuallyCorrected: corrected.isNotEmpty,
    correctedFields: corrected,
  );
}
