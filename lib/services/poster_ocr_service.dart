import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'event_parser.dart';

class PosterOcrResult {
  final List<OcrLine> lines;
  final String text;
  const PosterOcrResult({required this.lines, required this.text});
}

/// OCR poster dengan Google ML Kit Text Recognition (berjalan di perangkat).
class PosterOcrService {
  PosterOcrService._();

  static Future<PosterOcrResult> recognize(String imagePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognized = await recognizer.processImage(InputImage.fromFilePath(imagePath));
      final lines = <OcrLine>[];
      for (final block in recognized.blocks) {
        for (final line in block.lines) {
          final box = line.boundingBox;
          lines.add(OcrLine(
            text: line.text,
            left: box.left,
            top: box.top,
            width: box.width,
            height: box.height,
          ));
        }
      }
      return PosterOcrResult(lines: lines, text: recognized.text);
    } finally {
      await recognizer.close();
    }
  }
}
