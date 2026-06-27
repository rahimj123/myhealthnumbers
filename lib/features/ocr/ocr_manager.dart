import 'ocr_input.dart';
import 'ocr_provider.dart';

/// Manages tiered OCR execution and fallback selection.
class OcrManager {
  final OcrProvider primaryProvider;
  final OcrProvider fallbackProvider;
  final bool cloudFallbackOptIn;

  OcrManager({
    required this.primaryProvider,
    required this.fallbackProvider,
    this.cloudFallbackOptIn = false,
  });

  Future<OcrResult> recognizeText({required OcrInput input}) async {
    late final OcrResult primaryResult;
    try {
      primaryResult = await primaryProvider.recognizeText(input: input);
    } catch (_) {
      return fallbackProvider.recognizeText(input: input);
    }

    if (!_shouldUseFallback(primaryResult)) {
      return primaryResult;
    }

    if (!cloudFallbackOptIn) {
      return primaryResult;
    }

    return await fallbackProvider.recognizeText(input: input);
  }

  bool _shouldUseFallback(OcrResult result) {
    return result.confidence < 0.75 || result.text.isEmpty;
  }
}