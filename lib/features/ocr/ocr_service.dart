import 'ocr_input.dart';
import 'ocr_manager.dart';
import 'ocr_provider.dart';

class OcrService {
  final OcrManager manager;

  OcrService(this.manager);

  Future<OcrResult> scanFile(String filePath) async {
    final input = OcrInput(filePath: filePath);
    return manager.recognizeText(input: input);
  }
}
