// T-206 — Google ML Kit adapter for on-device text recognition.
//
// This is the ONLY file that touches ML Kit. It implements the domain's
// FuelTextRecognizer port by mapping ML Kit output onto the engine-agnostic
// RecognizedText types, so the parser and its tests stay ML-Kit-free
// (D206-2/44). Recognition is fully on-device — no network (D206-41).
//
// This file is exercised only on a physical device; it has no unit tests
// (ML Kit needs the platform channel). The parsing logic it feeds is covered
// by the pure tests against RecognizedText.

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart'
    as mlkit;

import '../domain/ocr/recognized_text.dart';

class MlKitTextRecognizer implements FuelTextRecognizer {
  MlKitTextRecognizer([mlkit.TextRecognizer? recognizer])
      : _recognizer = recognizer ??
            mlkit.TextRecognizer(script: mlkit.TextRecognitionScript.latin);

  final mlkit.TextRecognizer _recognizer;

  @override
  Future<RecognizedText> recognize(String imagePath) async {
    final input = mlkit.InputImage.fromFilePath(imagePath);
    final result = await _recognizer.processImage(input);
    // ML Kit's Latin recognizer often reports no per-line confidence. That null
    // is passed straight through: inventing a score here (the old `?? 1.0`)
    // would have told the rest of the layer that an unscored line was read with
    // 100% certainty. Unknown stays unknown — the threshold applies only to
    // confidences ML Kit actually reports (D206-4).
    final lines = <RecognizedLine>[
      for (final block in result.blocks)
        for (final line in block.lines)
          RecognizedLine(line.text, confidence: line.confidence),
    ];
    return RecognizedText(lines);
  }

  @override
  Future<void> dispose() => _recognizer.close();
}
