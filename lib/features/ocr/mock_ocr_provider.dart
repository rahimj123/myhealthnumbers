import 'ocr_input.dart';
import 'ocr_provider.dart';

class MockOcrProvider implements OcrProvider {
  final String mockText;
  final double mockConfidence;

  MockOcrProvider({this.mockText = 'Mock OCR output', this.mockConfidence = 0.95});

  @override
  Future<OcrResult> recognizeText({required OcrInput input}) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return OcrResult(text: mockText, confidence: mockConfidence);
  }
}
