import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'ocr_input.dart';
import 'ocr_provider.dart';

class GoogleMlKitOcrProvider implements OcrProvider {
  @override
  Future<OcrResult> recognizeText({required OcrInput input}) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final imagePath = input.filePath;
      if (imagePath == null || imagePath.isEmpty) {
        return const OcrResult(text: '', confidence: 0.0);
      }

      final inputImage = InputImage.fromFilePath(imagePath);
      final visionText = await recognizer.processImage(inputImage);
      final text = visionText.text;
      double confidence = 0.0;
      var elementCount = 0;

      for (final block in visionText.blocks) {
        for (final line in block.lines) {
          for (final element in line.elements) {
            confidence += element.confidence ?? 1.0;
            elementCount += 1;
          }
        }
      }

      if (elementCount > 0) {
        confidence /= elementCount;
      }

      return OcrResult(
        text: text,
        confidence: confidence.clamp(0.0, 1.0),
        textBlocks: visionText.blocks, // pass blocks for spatial ECG parsing
      );
    } finally {
      await recognizer.close();
    }
  }
}
