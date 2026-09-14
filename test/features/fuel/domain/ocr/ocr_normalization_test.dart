// T-206 — pure normalization tests: numbers, currency/units, OCR character
// correction, dates, and impossible-value gates. No Flutter, no ML Kit, no
// device — all deterministic (D206-18/22/25).

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/fuel/domain/ocr/ocr_normalization.dart';

void main() {
  group('normalizeNumber', () {
    test('single comma with two trailing digits is a decimal', () {
      expect(normalizeNumber('32,50'), 32.50);
    });

    test('comma with three trailing digits is a thousands separator', () {
      expect(normalizeNumber('3,250'), 3250);
      expect(normalizeNumber('12,450'), 12450);
    });

    test('single dot is a decimal', () {
      expect(normalizeNumber('102.50'), 102.50);
    });

    test('mixed separators: last separator is the decimal', () {
      expect(normalizeNumber('1,234.56'), 1234.56); // en
      expect(normalizeNumber('1.234,56'), 1234.56); // eu
    });

    test('multiple dots are thousands separators', () {
      expect(normalizeNumber('1.234.567'), 1234567);
    });

    test('non-numeric returns null', () {
      expect(normalizeNumber('abc'), isNull);
      expect(normalizeNumber(''), isNull);
    });
  });

  group('applyDigitCorrections', () {
    test('maps confusable letters to digits', () {
      expect(applyDigitCorrections('1O00'), '1000'); // O -> 0
      expect(applyDigitCorrections('B'), '8'); // B -> 8
      expect(applyDigitCorrections('12,45O'), '12,450');
    });

    test('leaves real digits and separators untouched', () {
      expect(applyDigitCorrections('12,450'), '12,450');
    });
  });

  group('extractNumber', () {
    test('normalizes the D206-18 representations', () {
      expect(extractNumber('32,50 L')!.value, 32.50);
      expect(extractNumber('₹3,250')!.value, 3250);
      expect(extractNumber('₹102.50/L')!.value, 102.50);
      expect(extractNumber('12,450 km')!.value, 12450);
    });

    test('reports auto-correction only when a token was changed', () {
      final corrected = extractNumber('1O00')!;
      expect(corrected.value, 1000);
      expect(corrected.wasAutoCorrected, isTrue);

      final clean = extractNumber('1000')!;
      expect(clean.value, 1000);
      expect(clean.wasAutoCorrected, isFalse);
    });

    test('returns null when there is no real digit', () {
      expect(extractNumber('OO'), isNull); // pure letters never become a number
      expect(extractNumber('litres'), isNull);
    });

    test('absorbs a space OCR inserted after the decimal point (D206-18)', () {
      expect(extractNumber('00554. 45')!.value, 554.45);
      expect(extractNumber('110. 89')!.value, 110.89);
      expect(extractNumber('00005. 00')!.value, 5.00);
    });

    test('normal decimals and integers are unchanged by the space fix', () {
      expect(extractNumber('554.45')!.value, 554.45);
      expect(extractNumber('110.89')!.value, 110.89);
      expect(extractNumber('554')!.value, 554);
    });
  });

  group('impossible-value gates (D206-25)', () {
    test('litres rejects zero and absurd, accepts a real fill', () {
      expect(isPlausibleLitres(0), isFalse);
      expect(isPlausibleLitres(9999), isFalse);
      expect(isPlausibleLitres(12.5), isTrue);
    });

    test('cost and price reject zero', () {
      expect(isPlausibleCost(0), isFalse);
      expect(isPlausibleCost(3250), isTrue);
      expect(isPlausiblePricePerLitre(0), isFalse);
      expect(isPlausiblePricePerLitre(102.5), isTrue);
    });

    test('odometer rejects negative, accepts zero and up', () {
      expect(isPlausibleOdometer(-1), isFalse);
      expect(isPlausibleOdometer(0), isTrue);
      expect(isPlausibleOdometer(12450), isTrue);
    });
  });

  group('parseOcrDate (D206-22)', () {
    test('parses the supported formats, day-first', () {
      expect(parseOcrDate('10 Sep 2026'), DateTime(2026, 9, 10));
      expect(parseOcrDate('10/09/2026'), DateTime(2026, 9, 10));
      expect(parseOcrDate('10-09-26'), DateTime(2026, 9, 10));
      expect(parseOcrDate('2026-09-10'), DateTime(2026, 9, 10)); // ISO
      expect(parseOcrDate('05/06/2026'), DateTime(2026, 6, 5)); // DD/MM
    });

    test('rejects impossible dates and non-dates, never invents (D206-9)', () {
      expect(parseOcrDate('31 Feb 2026'), isNull);
      expect(parseOcrDate('just a receipt'), isNull);
    });
  });
}
