// T-206 — analysis tests: cross-photo merge/consistency, date resolution, and
// correction tracking. Pure functions over hand-built suggestions.

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/fuel/domain/ocr/fuel_ocr_analysis.dart';
import 'package:mainstnd/features/fuel/domain/ocr/ocr_suggestions.dart';

FieldSuggestion<double> litres(double v, double conf,
        [FuelPhotoType src = FuelPhotoType.receipt]) =>
    FieldSuggestion(value: v, confidence: conf, source: src);

void main() {
  group('mergeAndCheck', () {
    test('empty input yields empty suggestions', () {
      expect(mergeAndCheck([]).isEmpty, isTrue);
    });

    test('picks the highest-confidence reading per field', () {
      final merged = mergeAndCheck([
        FuelOcrSuggestions(litres: litres(32.5, 0.80)),
        FuelOcrSuggestions(litres: litres(32.5, 0.95, FuelPhotoType.pumpMeter)),
      ]);
      expect(merged.litres!.value, 32.5);
      expect(merged.litres!.confidence, 0.95);
      expect(merged.warnings, isEmpty); // equal values -> no mismatch
    });

    test('cross-photo disagreement warns but keeps the value (D206-16/17)', () {
      final merged = mergeAndCheck([
        FuelOcrSuggestions(litres: litres(32.5, 0.90)),
        FuelOcrSuggestions(litres: litres(40.0, 0.90, FuelPhotoType.pumpMeter)),
      ]);
      expect(merged.litres, isNotNull); // still saveable
      expect(
        merged.warnings.map((w) => w.code),
        contains(OcrWarningCode.crossPhotoMismatch),
      );
    });

    test('pump math within 2% is consistent (D206-19)', () {
      final merged = mergeAndCheck([
        FuelOcrSuggestions(
          litres: litres(5, 0.9, FuelPhotoType.pumpMeter),
          pricePerLitre: FieldSuggestion(
              value: 100, confidence: 0.9, source: FuelPhotoType.pumpMeter),
          cost: FieldSuggestion(
              value: 500, confidence: 0.9, source: FuelPhotoType.pumpMeter),
        ),
      ]);
      expect(merged.warnings, isEmpty);
    });

    test('pump math beyond 2% warns (D206-19)', () {
      final merged = mergeAndCheck([
        FuelOcrSuggestions(
          litres: litres(5, 0.9, FuelPhotoType.pumpMeter),
          pricePerLitre: FieldSuggestion(
              value: 100, confidence: 0.9, source: FuelPhotoType.pumpMeter),
          cost: FieldSuggestion(
              value: 600, confidence: 0.9, source: FuelPhotoType.pumpMeter),
        ),
      ]);
      expect(
        merged.warnings.map((w) => w.code),
        contains(OcrWarningCode.pumpMathMismatch),
      );
    });
  });

  group('pump self-consistency uses one pump photo only (D206-19)', () {
    FieldSuggestion<double> pump(double v) => FieldSuggestion(
          value: v,
          confidence: 0.9,
          source: FuelPhotoType.pumpMeter,
        );
    FieldSuggestion<double> receipt(double v) => FieldSuggestion(
          value: v,
          confidence: 0.9,
          source: FuelPhotoType.receipt,
        );

    test('pump readings within 2% raise no pump-math warning', () {
      // 5 x 100 = 500 vs a printed total of 505 -> 0.99%, inside tolerance.
      final merged = mergeAndCheck([
        FuelOcrSuggestions(
          litres: pump(5),
          pricePerLitre: pump(100),
          cost: pump(505),
        ),
      ]);
      expect(
        merged.warnings.map((w) => w.code),
        isNot(contains(OcrWarningCode.pumpMathMismatch)),
      );
    });

    test('pump readings beyond 2% raise the warning', () {
      final merged = mergeAndCheck([
        FuelOcrSuggestions(
          litres: pump(5),
          pricePerLitre: pump(100),
          cost: pump(600),
        ),
      ]);
      expect(
        merged.warnings.map((w) => w.code),
        contains(OcrWarningCode.pumpMathMismatch),
      );
    });

    test('receipt values are never combined with pump values to form the check',
        () {
      // The receipt carries litres + cost; the pump carries only price/L. On
      // the MERGED values 32.5 x 110 = 3575 vs 3250 would look like a 10%
      // pump-math mismatch — but no single pump photo read all three, so no
      // pump-math warning may be raised at all.
      final merged = mergeAndCheck([
        FuelOcrSuggestions(litres: receipt(32.5), cost: receipt(3250)),
        FuelOcrSuggestions(pricePerLitre: pump(110)),
      ]);

      expect(merged.pricePerLitre!.value, 110); // still merged for the form
      expect(
        merged.warnings.map((w) => w.code),
        isNot(contains(OcrWarningCode.pumpMathMismatch)),
      );
    });

    test('an incomplete pump read raises no warning', () {
      // Volume and total read, price/L unreadable: nothing to check against.
      final merged = mergeAndCheck([
        FuelOcrSuggestions(litres: pump(5), cost: pump(600)),
      ]);
      expect(merged.warnings, isEmpty);
    });

    test('a warning never suppresses the values — the save still proceeds', () {
      final merged = mergeAndCheck([
        FuelOcrSuggestions(
          litres: pump(5),
          pricePerLitre: pump(100),
          cost: pump(600),
        ),
      ]);
      expect(merged.litres!.value, 5);
      expect(merged.pricePerLitre!.value, 100);
      expect(merged.cost!.value, 600); // advisory only (D206-17)
    });
  });

  group('resolveFillUpDate (D206-7/8/9/24)', () {
    final ocr = FieldSuggestion(
      value: DateTime(2026, 9, 10),
      confidence: 0.9,
      source: FuelPhotoType.receipt,
    );

    test('OCR date wins over photo metadata', () {
      final r = resolveFillUpDate(
        ocrDate: ocr,
        metadataDate: DateTime(2026, 1, 1),
        now: DateTime(2026, 9, 11),
      );
      expect(r.date, DateTime(2026, 9, 10));
      expect(r.warnings, isEmpty);
    });

    test('falls back to metadata when no OCR date', () {
      final r = resolveFillUpDate(
        metadataDate: DateTime(2026, 1, 1),
        now: DateTime(2026, 9, 11),
      );
      expect(r.date, DateTime(2026, 1, 1));
    });

    test('neither source yields no date (never invented)', () {
      expect(resolveFillUpDate(now: DateTime(2026, 9, 11)).date, isNull);
    });

    test('a future date is warned but still returned', () {
      final r = resolveFillUpDate(
        ocrDate: FieldSuggestion(
          value: DateTime(2027, 1, 1),
          confidence: 0.9,
          source: FuelPhotoType.receipt,
        ),
        now: DateTime(2026, 9, 11),
      );
      expect(r.date, DateTime(2027, 1, 1));
      expect(r.warnings.map((w) => w.code), contains(OcrWarningCode.futureDate));
    });
  });

  group('computeCorrections (D206-37..40, 49)', () {
    test('rider edits an OCR value -> corrected', () {
      final r = computeCorrections(
        suggested: {'litres': 32.5},
        finalValues: {'litres': 31.8},
      );
      expect(r.wasManuallyCorrected, isTrue);
      expect(r.correctedFields, ['litres']);
    });

    test('rider accepts an OCR value unchanged -> not corrected', () {
      final r = computeCorrections(
        suggested: {'litres': 32.5},
        finalValues: {'litres': 32.5},
      );
      expect(r.wasManuallyCorrected, isFalse);
      expect(r.correctedFields, isEmpty);
    });

    test('rider keeps an auto-corrected value -> not corrected (D206-39)', () {
      // The suggestion already holds the post-correction value the rider saw.
      final r = computeCorrections(
        suggested: {'odometerKm': 12450},
        finalValues: {'odometerKm': 12450},
      );
      expect(r.wasManuallyCorrected, isFalse);
    });

    test('OCR supplied nothing, rider typed a value -> not corrected (D206-40)',
        () {
      final r = computeCorrections(
        suggested: {'cost': null},
        finalValues: {'cost': 3250},
      );
      expect(r.wasManuallyCorrected, isFalse);
      expect(r.correctedFields, isEmpty);
    });

    test('only the changed fields are recorded', () {
      final r = computeCorrections(
        suggested: {'litres': 32.5, 'cost': 3250},
        finalValues: {'litres': 31.8, 'cost': 3250},
      );
      expect(r.correctedFields, ['litres']);
    });
  });
}
