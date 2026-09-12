// T-206 — engine-agnostic recognizer boundary.
//
// The pure parser (and its tests) depend ONLY on these plain types, never on
// ML Kit. That is the testable architecture boundary the ticket asks for: the
// core parser/recognizer has no network client and no ML Kit dependency, so
// parser tests run on any machine without an Android device (D206-44, and the
// on-device/no-network guarantee of D206-41).
//
// The real Google ML Kit implementation lives in
// data/mlkit_text_recognizer.dart and maps ML Kit output onto these types.

/// One recognized line of text and the confidence it was read with.
///
/// [confidence] is nullable on purpose. Google ML Kit's on-device Latin
/// recognizer frequently reports no per-line confidence, and the adapter passes
/// that absence through as null instead of substituting a fabricated score — a
/// missing confidence must never be read as a 100% confident line. The 0.70
/// threshold (D206-4) still applies to every confidence the engine *does*
/// report; eligibility for both cases is decided by `isConfidenceEligible`.
/// Tests construct lines with explicit confidences.
class RecognizedLine {
  const RecognizedLine(this.text, {this.confidence});
  final String text;
  final double? confidence;
}

/// The full recognizer output for one image: an ordered list of lines.
class RecognizedText {
  const RecognizedText(this.lines);
  final List<RecognizedLine> lines;

  /// All line text joined with newlines. Stored into the existing
  /// *OcrRawText model fields (D206-28) and used for debugging.
  String get fullText => lines.map((l) => l.text).join('\n');
}

/// On-device text recognition port. Implementations MUST perform recognition
/// entirely on-device with no network call (D206-41). The parser layer talks
/// only to this interface.
abstract class FuelTextRecognizer {
  /// Recognize text in the image at [imagePath]. Implementations should throw
  /// on failure; the service layer catches and degrades to manual entry
  /// (D206-27/31), so callers never see a raw exception.
  Future<RecognizedText> recognize(String imagePath);

  /// Release native resources (ML Kit recognizers must be closed).
  Future<void> dispose();
}
