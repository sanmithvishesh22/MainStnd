// T-206 — the OCR service the fill-up form calls.
//
// This is the only orchestration point: it runs recognition on-device via the
// FuelTextRecognizer port and hands the text to the pure parser. It has NO
// database, Firebase, or repository dependency (D206-46) — it returns
// suggestions and nothing more. Any recognizer failure degrades to empty
// suggestions so the form falls back to plain manual entry (D206-27/31), never
// an app error.

import 'fuel_ocr_parser.dart';
import 'ocr_suggestions.dart';
import 'recognized_text.dart';

class FuelOcrService {
  FuelOcrService(this._recognizer, [this._parser = const FuelOcrParser()]);

  final FuelTextRecognizer _recognizer;
  final FuelOcrParser _parser;

  /// Observability hook for engine failures. Unset by default (historical
  /// behavior). The fill-up form sets it around one scan so an engine
  /// exception can be surfaced distinctly from "text recognized but no
  /// fields parsed". Never affects the return contract.
  void Function(Object error)? onEngineError;

  /// Recognize [imagePath] and parse it as [type]. Runs immediately after a
  /// photo is captured/selected and again on retry or replacement (D206-29/33/
  /// 34) — each call is independent, so concurrent per-photo jobs don't
  /// interfere (D206-43). Returns [FuelOcrSuggestions.empty] on any failure.
  Future<FuelOcrSuggestions> processPhoto({
    required String imagePath,
    required FuelPhotoType type,
  }) async {
    RecognizedText recognized;
    try {
      recognized = await _recognizer.recognize(imagePath);
    } catch (e) {
      onEngineError?.call(e);
      return FuelOcrSuggestions.empty;
    }
    return _parser.parse(recognized, type);
  }

  /// Release the underlying recognizer's native resources.
  Future<void> dispose() => _recognizer.dispose();
}
