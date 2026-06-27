import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthnumbers/features/ocr/document_extraction_provider.dart';
import 'package:myhealthnumbers/features/ocr/future_ai_document_providers.dart';
import 'package:myhealthnumbers/features/ocr/google_mlkit_ocr_provider.dart';
import 'package:myhealthnumbers/features/ocr/ocr_provider.dart';

void main() {
  test('Google ML Kit remains the default OCR provider type', () {
    final provider = GoogleMlKitOcrProvider();

    expect(provider, isA<OcrProvider>());
  });

  test('MinerU is modeled as a non-Android optional extraction provider', () {
    final provider = MinerUDocumentExtractionProvider();

    expect(provider.engine, DocumentExtractionEngine.minerU);
    expect(provider.runsOnAndroidDevice, isFalse);
  });

  test('InternVL small model is modeled as a non-Android optional extraction provider', () {
    final provider = InternVlDocumentExtractionProvider();

    expect(provider.engine, DocumentExtractionEngine.internVlSmall);
    expect(provider.runsOnAndroidDevice, isFalse);
  });
}
