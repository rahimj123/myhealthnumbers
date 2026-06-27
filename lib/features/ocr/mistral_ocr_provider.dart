import 'ocr_input.dart';
import 'ocr_provider.dart';

/// Placeholder provider for optional cloud OCR fallback.
///
/// This class is intended as a future extension point only. It is not used by default.
class OptionalMistralOcrProvider implements OcrProvider {
  @override
  Future<OcrResult> recognizeText({required OcrInput input}) async {
    return const OcrResult(
      text: 'Mistral OCR fallback is not configured.',
      confidence: 0.0,
    );
  }
}
