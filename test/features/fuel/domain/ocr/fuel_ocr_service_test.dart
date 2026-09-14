// T-206 — service tests. A fake recognizer stands in for ML Kit, so the
// service's orchestration and graceful fallback are testable without a device
// (D206-27/31/34). The service has no DB/Firebase dependency (D206-46).

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/fuel/domain/ocr/fuel_ocr_service.dart';
import 'package:mainstnd/features/fuel/domain/ocr/ocr_suggestions.dart';
import 'package:mainstnd/features/fuel/domain/ocr/recognized_text.dart';

/// A recognizer whose behaviour the test controls: it can return canned lines
/// per image path, or throw to simulate an OCR/init failure.
class FakeRecognizer implements FuelTextRecognizer {
  FakeRecognizer(this._byPath);
  final Map<String, RecognizedText> _byPath;
  bool shouldThrow = false;
  int calls = 0;
  bool disposed = false;

  @override
  Future<RecognizedText> recognize(String imagePath) async {
    calls++;
    if (shouldThrow) throw StateError('OCR unavailable');
    return _byPath[imagePath] ?? const RecognizedText([]);
  }

  @override
  Future<void> dispose() async => disposed = true;
}

void main() {
  final receipt = RecognizedText([
    const RecognizedLine('Litres 32.50'),
    const RecognizedLine('Total 3250'),
  ]);
  final pump = RecognizedText([
    const RecognizedLine('VOLUME 5.00'),
    const RecognizedLine('PRICE 100.00'),
    const RecognizedLine('AMOUNT 500.00'),
  ]);

  test('returns structured, typed suggestions on success (D206-45)', () async {
    final service = FuelOcrService(FakeRecognizer({'r.jpg': receipt}));
    final s = await service.processPhoto(
      imagePath: 'r.jpg',
      type: FuelPhotoType.receipt,
    );
    expect(s, isA<FuelOcrSuggestions>());
    expect(s.litres!.value, 32.50);
    expect(s.cost!.value, 3250);
  });

  test('recognizer failure degrades to empty, not an error (D206-27/31)',
      () async {
    final fake = FakeRecognizer({})..shouldThrow = true;
    final service = FuelOcrService(fake);
    final s = await service.processPhoto(
      imagePath: 'r.jpg',
      type: FuelPhotoType.receipt,
    );
    expect(s.isEmpty, isTrue); // form falls back to manual entry
  });

  test('retry after a failure recognizes on the next call (D206-34)', () async {
    final fake = FakeRecognizer({'r.jpg': receipt})..shouldThrow = true;
    final service = FuelOcrService(fake);

    final first = await service.processPhoto(
      imagePath: 'r.jpg',
      type: FuelPhotoType.receipt,
    );
    expect(first.isEmpty, isTrue);

    fake.shouldThrow = false; // rider taps "Retry OCR"
    final second = await service.processPhoto(
      imagePath: 'r.jpg',
      type: FuelPhotoType.receipt,
    );
    expect(second.litres!.value, 32.50);
    expect(fake.calls, 2);
  });

  test('replacing a photo re-runs OCR for the new image/type (D206-33/48)',
      () async {
    final service = FuelOcrService(
      FakeRecognizer({'r.jpg': receipt, 'p.jpg': pump}),
    );

    final r = await service.processPhoto(
      imagePath: 'r.jpg',
      type: FuelPhotoType.receipt,
    );
    expect(r.pricePerLitre, isNull); // this receipt has no explicit rate label

    final p = await service.processPhoto(
      imagePath: 'p.jpg',
      type: FuelPhotoType.pumpMeter,
    );
    expect(p.pricePerLitre!.value, 100.00); // pump does
  });

  test('dispose releases the recognizer', () async {
    final fake = FakeRecognizer({});
    await FuelOcrService(fake).dispose();
    expect(fake.disposed, isTrue);
  });
}
