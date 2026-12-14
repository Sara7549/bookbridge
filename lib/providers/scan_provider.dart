import 'package:flutter/foundation.dart';

import '../models/book.dart';
import '../services/books_service.dart';
import '../services/cover_text_service.dart';
import '../services/gemini_service.dart';

/// Returns a clean ISBN-13 or ISBN-10 from scanned or typed text, or null
/// if it is not a valid book number. The check digit is verified, so a
/// misread barcode is ignored instead of giving a wrong book.
String? cleanIsbn(String raw) {
  final text = raw.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');

  if (RegExp(r'^\d{13}$').hasMatch(text) && (text.startsWith('978') || text.startsWith('979'))) {
    var sum = 0;
    for (var i = 0; i < 12; i++) {
      sum += int.parse(text[i]) * (i.isEven ? 1 : 3);
    }
    final check = (10 - sum % 10) % 10;
    return check == int.parse(text[12]) ? text : null;
  }

  if (RegExp(r'^\d{9}[\dX]$').hasMatch(text)) {
    var sum = 0;
    for (var i = 0; i < 9; i++) {
      sum += int.parse(text[i]) * (10 - i);
    }
    final last = text[9] == 'X' ? 10 : int.parse(text[9]);
    return (sum + last) % 11 == 0 ? text : null;
  }
  return null;
}

/// State of the "scan a book" screen: looks the book up and keeps the candidates.
class ScanProvider extends ChangeNotifier {
  ScanProvider(this._books, this._cover, this._gemini);

  final BooksService _books;
  final CoverTextService _cover;
  final GeminiService _gemini;

  bool _isLoading = false;
  bool _searched = false;
  String? _error;
  List<Book> _candidates = const [];
  String _ocrText = '';
  String? _source; // how the cover was read, shown to the user
  int _requestId = 0; // ignore answers that arrive after a newer request

  bool get isLoading => _isLoading;
  bool get searched => _searched;
  String? get error => _error;
  List<Book> get candidates => _candidates;
  String get ocrText => _ocrText;
  String? get source => _source;

  void clear() {
    _requestId++;
    _isLoading = false;
    _searched = false;
    _error = null;
    _candidates = const [];
    _ocrText = '';
    _source = null;
    notifyListeners();
  }

  Future<void> lookupIsbn(String isbn) => _search('isbn:$isbn');

  Future<void> searchText(String text) {
    final t = text.trim();
    if (t.length < 2) return Future.value();
    return _search(t);
  }

  /// Identifies the book from a cover photo. Gemini (an AI model that can see
  /// the picture) is tried first. If it is not set up, offline or out of quota,
  /// ML Kit reads the text on the phone instead.
  Future<void> readCover(String imagePath) async {
    final id = ++_requestId;
    _begin();
    String? note;

    if (_gemini.isConfigured) {
      try {
        final guess = await _gemini.identifyCover(imagePath);
        if (id != _requestId) return;
        if (guess != null) {
          _ocrText = guess.searchText;
          _source = 'Identified with Gemini AI';
          await _run(guess.queries, id);
          return;
        }
        note = 'Gemini could not tell which book this is.';
      } on GeminiException catch (e) {
        if (id != _requestId) return;
        note = 'Gemini was not available (${e.message}).';
      }
    }

    // Fallback: read the text on the phone with ML Kit.
    try {
      final text = await _cover.readCover(imagePath);
      if (id != _requestId) return;
      _ocrText = text;
      _source = note == null
          ? 'Read on your phone (text recognition)'
          : '$note Read on your phone instead.';
      if (text.isEmpty) {
        _error = 'No readable text was found. Try a clearer photo of the front cover, '
            'or type the title below.';
        _isLoading = false;
        notifyListeners();
        return;
      }
      await _run([text], id);
    } catch (_) {
      if (id != _requestId) return;
      _error = 'Could not read this photo. Try again in better light.';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _search(String query) async {
    final id = ++_requestId;
    _begin();
    await _run([query], id);
  }

  void _begin() {
    _isLoading = true;
    _searched = false;
    _error = null;
    _source = null;
    _candidates = const [];
    notifyListeners();
  }

  /// Tries the searches in order and keeps the first one that finds books.
  Future<void> _run(List<String> queries, int id) async {
    try {
      var found = <Book>[];
      for (final query in queries) {
        found = await _books.search(query);
        if (id != _requestId) return;
        if (found.isNotEmpty) break;
      }
      _candidates = found.take(6).toList();
      _searched = true;
    } on BooksException catch (e) {
      if (id != _requestId) return;
      _error = e.message;
    } finally {
      if (id == _requestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }
}
