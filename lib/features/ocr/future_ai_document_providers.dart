import 'document_extraction_provider.dart';
import 'ocr_input.dart';

class MinerUDocumentExtractionProvider extends OptionalRemoteDocumentExtractionProvider {
  @override
  DocumentExtractionEngine get engine => DocumentExtractionEngine.minerU;

  @override
  Future<DocumentExtractionResult> extractDocument({required OcrInput input}) {
    throw UnsupportedError('MinerU extraction is an optional remote/server provider and is not bundled in the Android app.');
  }
}

class InternVlDocumentExtractionProvider extends OptionalRemoteDocumentExtractionProvider {
  // InternVL3-8B is explicitly excluded from on-device use.
  // This placeholder targets InternVL 1B/2B quantized variants only.
  @override
  DocumentExtractionEngine get engine => DocumentExtractionEngine.internVlSmall;

  @override
  Future<DocumentExtractionResult> extractDocument({required OcrInput input}) {
    throw UnsupportedError('InternVL (1B/2B) extraction is an optional remote/server provider and is not bundled in the Android app.');
  }
}
