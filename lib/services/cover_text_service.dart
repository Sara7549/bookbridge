import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Reads the text on a book cover with ML Kit text recognition.
/// Everything runs on the phone: the photo is not sent anywhere.
class CoverTextService {
  final TextRecognizer _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  /// Returns the biggest lines of text on the cover (usually the title and
  /// the author) joined into one search phrase. Empty if nothing was found.
  Future<String> readCover(String imagePath) async {
    final result = await _recognizer.processImage(InputImage.fromFilePath(imagePath));

    final lines = <TextLine>[];
    for (final block in result.blocks) {
      lines.addAll(block.lines);
    }

    // On a cover the title is printed biggest, so sort by the height of each line.
    lines.sort((a, b) => b.boundingBox.height.compareTo(a.boundingBox.height));

    final picked = lines
        .map((l) => l.text.trim())
        .where((t) => t.length > 2 && RegExp(r'[A-Za-z]').hasMatch(t))
        .take(4)
        .toList();
    return picked.join(' ');
  }

  void dispose() => _recognizer.close();
}
