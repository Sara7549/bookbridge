import 'package:image_picker/image_picker.dart';

import 'book.dart';

/// What the scan screen hands back: the book the user confirmed and, if it
/// was found from a cover photo, that photo (so it can be used for a listing).
class ScanResult {
  const ScanResult(this.book, {this.coverPhoto});

  final Book book;
  final XFile? coverPhoto;
}
