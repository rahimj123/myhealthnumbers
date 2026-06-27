import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'ocr_input.dart';

abstract class OcrProvider {
  /// Extract text from the given image or PDF data.
  ///
  /// Returns the raw recognized text, confidence score, and optionally the
  /// raw ML Kit [TextBlock] list for spatial parsing (ECG table detection).
  Future<OcrResult> recognizeText({required OcrInput input});
}

class OcrResult {
  final String text;
  final double confidence;

  /// Raw ML Kit text blocks — populated only by [GoogleMlKitOcrProvider].
  /// Null for mock / cloud providers. Used by [EcgSpatialParser] for
  /// bounding-box–aware measurement extraction.
  final List<TextBlock>? textBlocks;

  const OcrResult({
    required this.text,
    required this.confidence,
    this.textBlocks,
  });
}
