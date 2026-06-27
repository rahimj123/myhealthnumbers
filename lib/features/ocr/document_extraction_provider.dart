import 'ocr_input.dart';

enum DocumentExtractionEngine {
  googleMlKit,
  minerU,
  internVlSmall,
}

class DocumentExtractionResult {
  final String text;
  final double confidence;
  final DocumentExtractionEngine engine;
  final Map<String, Object?> structuredFields;

  const DocumentExtractionResult({
    required this.text,
    required this.confidence,
    required this.engine,
    this.structuredFields = const {},
  });
}

abstract class DocumentExtractionProvider {
  DocumentExtractionEngine get engine;

  bool get runsOnAndroidDevice;

  Future<DocumentExtractionResult> extractDocument({required OcrInput input});
}

abstract class OptionalRemoteDocumentExtractionProvider implements DocumentExtractionProvider {
  @override
  bool get runsOnAndroidDevice => false;
}
