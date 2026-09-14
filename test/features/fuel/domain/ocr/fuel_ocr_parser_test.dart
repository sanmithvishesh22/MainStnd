// T-206 — parser tests. Pure: recognized text is built line-by-line here with
// explicit confidences, so no ML Kit or device is involved (D206-44).

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/fuel/domain/ocr/fuel_ocr_parser.dart';
import 'package:mainstnd/features/fuel/domain/ocr/ocr_suggestions.dart';
import 'package:mainstnd/features/fuel/domain/ocr/recognized_text.dart';

const parser = FuelOcrParser();

RecognizedText lines(List<RecognizedLine> l) => RecognizedText(l);

void main() {
  group('receipt (D206-12: litres, cost, date, explicit rate)', () {
    test('extracts litres, cost and date; no rate label means no price/L', () {
      final s = parser.parse(
        lines([
          const RecognizedLine('Indian Oil Corp'),
          const RecognizedLine('Litres 32.50'),
          const RecognizedLine('Total \u{20B9}3,250'),
          const RecognizedLine('Date 10/09/2026'),
        ]),
        FuelPhotoType.receipt,
      );

      expect(s.litres!.value, 32.50);
      expect(s.cost!.value, 3250);
      expect(s.date!.value, DateTime(2026, 9, 10));
      expect(s.pricePerLitre, isNull);
      expect(s.litres!.source, FuelPhotoType.receipt);
    });

    test('extracts an explicit receipt rate as price/L (D206-12)', () {
      // Real-pump receipt fields, including ML Kit's space after the decimal.
      final s = parser.parse(
        lines([
          const RecognizedLine('Rate (Rs/L) : 110. 89'),
          const RecognizedLine('Volume(L): 00005. 00'),
          const RecognizedLine('Amount (Rs) : 00554. 45'),
        ]),
        FuelPhotoType.receipt,
      );

      expect(s.litres!.value, 5.0);
      expect(s.pricePerLitre!.value, 110.89);
      expect(s.cost!.value, 554.45);
      expect(s.pricePerLitre!.source, FuelPhotoType.receipt);
    });

    test('price/L is read from the rate label, never inferred from cost/litres',
        () {
      final s = parser.parse(
        lines([
          const RecognizedLine('Rate (Rs/L) : 110.89'),
          const RecognizedLine('Volume(L): 5.00'),
          const RecognizedLine('Amount (Rs) : 500.00'), // inconsistent on purpose
        ]),
        FuelPhotoType.receipt,
      );
      expect(s.pricePerLitre!.value, 110.89); // the label, not 500 / 5 = 100
      expect(s.cost!.value, 500.00);
    });

    test('a receipt bare "Total Price" is the total, never price/L', () {
      final s = parser.parse(
        lines([const RecognizedLine('Total Price 554.45')]),
        FuelPhotoType.receipt,
      );
      expect(s.cost!.value, 554.45);
      expect(s.pricePerLitre, isNull);
    });

    test('handles "value unit" order (32.50 Litres)', () {
      final s = parser.parse(
        lines([const RecognizedLine('32.50 Litres')]),
        FuelPhotoType.receipt,
      );
      expect(s.litres!.value, 32.50);
    });
  });

  group('confidence threshold (D206-4/5)', () {
    test('drops fields below 0.70 but keeps others (field-by-field)', () {
      final s = parser.parse(
        lines([
          const RecognizedLine('Litres 32.50', confidence: 0.50), // dropped
          const RecognizedLine('Total 3250', confidence: 0.95), // kept
        ]),
        FuelPhotoType.receipt,
      );
      expect(s.litres, isNull);
      expect(s.cost!.value, 3250);
    });

    test('a line exactly at 0.70 is eligible', () {
      final s = parser.parse(
        lines([const RecognizedLine('Litres 32.50', confidence: 0.70)]),
        FuelPhotoType.receipt,
      );
      expect(s.litres!.value, 32.50);
    });
  });

  group('unreported confidence is never fabricated (D206-4)', () {
    test('a line with no reported confidence is eligible', () {
      // ML Kit's Latin recognizer often reports no per-line confidence.
      // Rejecting those lines would disable OCR on a real device.
      final s = parser.parse(
        lines([const RecognizedLine('Litres 32.50')]),
        FuelPhotoType.receipt,
      );
      expect(s.litres!.value, 32.50);
    });

    test('an unreported confidence stays null, it does not become 1.0', () {
      final s = parser.parse(
        lines([const RecognizedLine('Litres 32.50')]),
        FuelPhotoType.receipt,
      );
      expect(s.litres!.confidence, isNull);
    });

    test('a reported confidence below 0.70 is still rejected', () {
      final s = parser.parse(
        lines([const RecognizedLine('Litres 32.50', confidence: 0.69)]),
        FuelPhotoType.receipt,
      );
      expect(s.litres, isNull);
    });

    test('the eligibility gate admits unknown, honours the 0.70 threshold', () {
      expect(isConfidenceEligible(null), isTrue);
      expect(isConfidenceEligible(0.70), isTrue);
      expect(isConfidenceEligible(0.6999), isFalse);
    });

    test('a reported confidence outranks an unreported one', () {
      expect(isStrongerConfidence(0.5, null), isTrue);
      expect(isStrongerConfidence(null, 0.5), isFalse);
      expect(isStrongerConfidence(0.9, 0.8), isTrue);
      expect(isStrongerConfidence(0.8, 0.8), isFalse); // equal is not stronger
      expect(isStrongerConfidence(null, null), isFalse);
    });
  });

  group('multiple candidates for one field (D206-11)', () {
    test('a later stronger reading displaces an earlier weaker one', () {
      final s = parser.parse(
        lines([
          const RecognizedLine('Litres 30.00', confidence: 0.72), // eligible
          const RecognizedLine('Total Litres 32.50', confidence: 0.95),
        ]),
        FuelPhotoType.receipt,
      );
      expect(s.litres!.value, 32.50); // not simply the first match
      expect(s.litres!.confidence, 0.95);
    });

    test('an earlier stronger reading is not displaced by a later weaker one',
        () {
      final s = parser.parse(
        lines([
          const RecognizedLine('Litres 32.50', confidence: 0.95),
          const RecognizedLine('Litres 30.00', confidence: 0.72),
        ]),
        FuelPhotoType.receipt,
      );
      expect(s.litres!.value, 32.50);
    });

    test('an unscored line loses to a scored one regardless of order', () {
      final s = parser.parse(
        lines([
          const RecognizedLine('Litres 30.00'), // unknown confidence
          const RecognizedLine('Litres 32.50', confidence: 0.85),
        ]),
        FuelPhotoType.receipt,
      );
      expect(s.litres!.value, 32.50);
    });

    test('on equal confidence the more specific label wins', () {
      // Both lines are unscored, so the tie breaks on label specificity:
      // 'price/l' is a more specific price-per-litre label than 'rate'.
      final s = parser.parse(
        lines([
          const RecognizedLine('RATE 101.00'),
          const RecognizedLine('PRICE/L 102.50'),
        ]),
        FuelPhotoType.pumpMeter,
      );
      expect(s.pricePerLitre!.value, 102.50);
    });
  });

  group('pump meter (D206-13)', () {
    test('extracts volume, price/L and total with contextual labels', () {
      final s = parser.parse(
        lines([
          const RecognizedLine('VOLUME 5.00'),
          const RecognizedLine('PRICE 100.00'),
          const RecognizedLine('AMOUNT 500.00'),
        ]),
        FuelPhotoType.pumpMeter,
      );
      expect(s.litres!.value, 5.00);
      expect(s.pricePerLitre!.value, 100.00);
      expect(s.cost!.value, 500.00);
    });

    test('"PRICE PER LITRE 100" is price/L, not volume (precedence)', () {
      final s = parser.parse(
        lines([const RecognizedLine('PRICE PER LITRE 100')]),
        FuelPhotoType.pumpMeter,
      );
      expect(s.pricePerLitre!.value, 100);
      expect(s.litres, isNull);
    });
  });

  group('odometer (D206-14/15)', () {
    test('reads odometer and a coarse gauge; tank-full is only a hint', () {
      final s = parser.parse(
        lines([
          const RecognizedLine('ODO 12450 km'),
          const RecognizedLine('FUEL 75%'),
        ]),
        FuelPhotoType.odometer,
      );
      expect(s.odometerKm!.value, 12450);
      expect(s.fuelGauge!.value, FuelGaugeLevel.threeQuarter);
      expect(s.tankFullSuggestion, isFalse);
    });

    test('gauge percentages snap to coarse steps (D206-20)', () {
      FuelGaugeLevel? gaugeOf(String t) => parser
          .parse(lines([RecognizedLine(t)]), FuelPhotoType.odometer)
          .fuelGauge
          ?.value;

      expect(gaugeOf('80%'), FuelGaugeLevel.threeQuarter); // 80 -> 75
      expect(gaugeOf('45%'), FuelGaugeLevel.half); // 45 -> 50
      expect(gaugeOf('FULL'), FuelGaugeLevel.full);
      expect(gaugeOf('E'), FuelGaugeLevel.empty);
    });

    test('a FULL gauge suggests tank-full (still just a suggestion)', () {
      final s = parser.parse(
        lines([const RecognizedLine('Tank FULL')]),
        FuelPhotoType.odometer,
      );
      expect(s.tankFullSuggestion, isTrue);
    });

    test('corrects confusable digits in the reading (D206-21)', () {
      final s = parser.parse(
        lines([const RecognizedLine('12,45O km')]), // letter O
        FuelPhotoType.odometer,
      );
      expect(s.odometerKm!.value, 12450);
      expect(s.odometerKm!.wasAutoCorrected, isTrue);
    });
  });

  group('impossible values rejected, field left empty (D206-25)', () {
    test('litres of 0 and 9999 are dropped', () {
      final zero = parser.parse(
        lines([const RecognizedLine('Litres 0')]),
        FuelPhotoType.receipt,
      );
      expect(zero.litres, isNull);

      final absurd = parser.parse(
        lines([const RecognizedLine('Litres 9999')]),
        FuelPhotoType.receipt,
      );
      expect(absurd.litres, isNull);
    });
  });

  test('a photo with no recognizable fields yields empty suggestions', () {
    final s = parser.parse(
      lines([const RecognizedLine('THANK YOU VISIT AGAIN')]),
      FuelPhotoType.receipt,
    );
    expect(s.isEmpty, isTrue);
  });
}
