import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthnumbers/features/ocr/ocr_manager.dart';
import 'package:myhealthnumbers/features/ocr/mock_ocr_provider.dart';
import 'package:myhealthnumbers/features/ocr/ocr_input.dart';

void main() {
  test('returns primary result when confidence is high', () async {
    final manager = OcrManager(
      primaryProvider: MockOcrProvider(mockText: 'Hello', mockConfidence: 0.95),
      fallbackProvider: MockOcrProvider(mockText: 'Fallback', mockConfidence: 0.99),
      cloudFallbackOptIn: true,
    );

    final result = await manager.recognizeText(input: const OcrInput());
    expect(result.text, 'Hello');
  });

  test('uses fallback only when low confidence and opt-in is enabled', () async {
    final manager = OcrManager(
      primaryProvider: MockOcrProvider(mockText: 'Weak', mockConfidence: 0.5),
      fallbackProvider: MockOcrProvider(mockText: 'Strong', mockConfidence: 0.9),
      cloudFallbackOptIn: true,
    );

    final result = await manager.recognizeText(input: const OcrInput());
    expect(result.text, 'Strong');
  });
}
