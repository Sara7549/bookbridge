import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/recommendation.dart';
import '../services/books_service.dart';
import '../services/gemini_service.dart';

/// Personalised book suggestions. The reader's interests and recent searches
/// go to Gemini, which proposes books; each one is then checked against
/// Google Books so that only real books with covers and details are shown.
/// Interests and the last suggestions are saved per account on the phone.
class RecommendationProvider extends ChangeNotifier {
  RecommendationProvider(this._gemini, this._books);

  final GeminiService _gemini;
  final BooksService _books;

  static const allGenres = [
    'Fiction',
    'Fantasy',
    'Science fiction',
    'Mystery and thriller',
    'Romance',
    'Historical fiction',
    'Self-help',
    'Business and economics',
    'History',
    'Biography',
    'Science',
    'Technology',
    'Philosophy',
    'Religion and spirituality',
    'Poetry',
    'Children',
    'Comics and manga',
    'Health',
    'Cooking',
    'Art and design',
  ];

  String? _uid;
  Set<String> _genres = {};
  String _about = '';
  List<Recommendation> _items = [];
  DateTime? _updatedAt;
  bool _isLoading = false;
  String? _error;
  int _requestId = 0;

  Set<String> get genres => _genres;
  String get about => _about;
  List<Recommendation> get items => _items;
  DateTime? get updatedAt => _updatedAt;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasInterests => _genres.isNotEmpty || _about.trim().isNotEmpty;
  bool get isAvailable => _gemini.isConfigured;

  String _key(String name) => '${_uid}_rec_$name';

  /// Called when the signed-in user changes (it runs while the tree builds,
  /// so it must not call notifyListeners).
  void setUser(String? uid) {
    if (uid == _uid) return;
    _uid = uid;
    _requestId++;
    _genres = {};
    _about = '';
    _items = [];
    _updatedAt = null;
    _isLoading = false;
    _error = null;
    if (uid != null) Future.microtask(_load);
  }

  Future<void> _load() async {
    final uid = _uid;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (uid != _uid) return;
      _genres = (prefs.getStringList(_key('genres')) ?? []).toSet();
      _about = prefs.getString(_key('about')) ?? '';
      final millis = prefs.getInt(_key('time'));
      _updatedAt = millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
      final raw = prefs.getString(_key('items'));
      if (raw != null) {
        _items = (json.decode(raw) as List)
            .whereType<Map<String, dynamic>>()
            .map(Recommendation.fromJson)
            .toList();
      }
    } catch (_) {
      // A broken cache is not worth an error message.
    }
    if (uid == _uid) notifyListeners();
  }

  Future<void> saveInterests(Set<String> genres, String about) async {
    _genres = {...genres};
    _about = about.trim().length > 300 ? about.trim().substring(0, 300) : about.trim();
    notifyListeners();
    if (_uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key('genres'), _genres.toList());
      await prefs.setString(_key('about'), _about);
    } catch (_) {}
  }

  Future<void> refresh(List<String> recentSearches) async {
    if (!_gemini.isConfigured) {
      _error = 'Recommendations need the Gemini key (GEMINI_API_KEY in the .env file).';
      notifyListeners();
      return;
    }
    if (!hasInterests && recentSearches.isEmpty) {
      _error = 'Choose a few interests first, so there is something to base suggestions on.';
      notifyListeners();
      return;
    }

    final id = ++_requestId;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final titles = await _gemini.recommend(
        genres: _genres.toList(),
        about: _about,
        recentSearches: recentSearches.take(6).toList(),
      );
      if (id != _requestId) return;

      final checked = await Future.wait(titles.take(8).map(_verify));
      if (id != _requestId) return;

      final seen = <String>{};
      final found = <Recommendation>[
        for (final r in checked)
          if (r != null && seen.add(r.book.id)) r,
      ];

      if (found.isEmpty) {
        _error = 'No suggestions could be found. Try different interests.';
      } else {
        _items = found;
        _updatedAt = DateTime.now();
        await _saveItems();
      }
    } on GeminiException catch (e) {
      if (id != _requestId) return;
      _error = 'Gemini is not available (${e.message}).';
    } catch (_) {
      if (id != _requestId) return;
      _error = 'Something went wrong while looking for suggestions. Please try again.';
    } finally {
      if (id == _requestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  /// Finds the suggested book in Google Books (exact title and author first).
  Future<Recommendation?> _verify(RecommendedTitle t) async {
    final title = t.title.replaceAll('"', '');
    final author = t.author.replaceAll('"', '');
    try {
      for (final query in ['intitle:"$title" inauthor:"$author"', 'intitle:"$title"']) {
        final found = await _books.search(query);
        if (found.isNotEmpty) return Recommendation(book: found.first, reason: t.reason);
      }
    } on BooksException {
      return null;
    }
    return null;
  }

  Future<void> _saveItems() async {
    if (_uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key('items'), json.encode(_items.map((r) => r.toJson()).toList()));
      await prefs.setInt(_key('time'), (_updatedAt ?? DateTime.now()).millisecondsSinceEpoch);
    } catch (_) {}
  }
}
