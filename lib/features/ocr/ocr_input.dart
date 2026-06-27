import 'dart:typed_data';

enum OcrImageFormat { nv21, yuv420 }

enum OcrImageRotation { rotation0deg, rotation90deg, rotation180deg, rotation270deg }

class OcrInput {
  final Uint8List? bytes;
  final String? filePath;
  final int width;
  final int height;
  final OcrImageFormat format;
  final OcrImageRotation rotation;

  const OcrInput({
    this.bytes,
    this.filePath,
    this.width = 0,
    this.height = 0,
    this.format = OcrImageFormat.nv21,
    this.rotation = OcrImageRotation.rotation0deg,
  });
}
