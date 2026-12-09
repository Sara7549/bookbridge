import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/book.dart';
import '../services/books_service.dart';

class BooksProvider extends ChangeNotifier {
  BooksProvider(this._service);

  final BooksService _service;

  String? _uid; // the signed-in account this state belongs to
  List<Book> _results = [];
  List<String> _recent = [];
  String _query = '';
  String? _language; // null = any language
  bool _isLoading = false;
  bool _hasSearched = false;
  String? _error;
  int _requestId = 0; // ignores answers that arrive after a newer search

  List<Book> get results => _results;
  List<String> get recentSearches => _recent;
  String get query => _query;
  String? get language => _language;
  bool get isLoading => _isLoading;
  bool get hasSearched => _hasSearched;
  String? get error => _error;

  // Every account gets its own cache keys, so accounts never see each other's searches.
  String _key(String name) => '${_uid}_$name';

  /// Called by the ChangeNotifierProxyProvider whenever the signed-in user changes.
  /// It runs while the widget tree is building, so it must not call notifyListeners.
  void setUser(String? uid) {
    if (uid == _uid) return;
    _uid = uid;
    _requestId++; // drop any search still in flight for the previous account
    _results = [];
    _recent = [];
    _query = '';
    _language = null;
    _isLoading = false;
    _hasSearched = false;
    _error = null;
    if (uid != null) Future.microtask(_load);
  }

  /// Loads this account's recent searches and last results from SharedPreferences.
  Future<void> _load() async {
    final uid = _uid;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (uid != _uid) return; // the user changed while we were reading
      _recent = prefs.getStringList(_key('recent_searches')) ?? [];
      final raw = prefs.getString(_key('last_results'));
      if (raw != null) {
        final list = json.decode(raw) as List;
        _results = list.whereType<Map<String, dynamic>>().map(Book.fromJson).toList();
        _query = prefs.getString(_key('last_query')) ?? '';
        _hasSearched = _results.isNotEmpty;
      }
    } catch (_) {
      // A broken cache is not worth showing an error for.
    }
    if (uid == _uid) notifyListeners();
  }

  Future<void> search(String text) async {
    final q = text.trim();
    if (q.isEmpty) return;

    final id = ++_requestId;
    _query = q;
    _isLoading = true;
    _error = null;
    _hasSearched = true;
    notifyListeners();

    try {
      final found = await _service.search(q, language: _language);
      if (id != _requestId) return;
      _results = found;
      await _saveRecent(q);
      await _saveResults();
    } on BooksException catch (e) {
      if (id != _requestId) return;
      _error = e.message;
      _results = [];
    } finally {
      if (id == _requestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  /// Restricts results to one language, or null for any. Repeats the current search.
  void setLanguage(String? language) {
    if (language == _language) return;
    _language = language;
    notifyListeners();
    if (_query.isNotEmpty) search(_query);
  }

  Future<void> removeRecent(String q) async {
    _recent = _recent.where((e) => e != q).toList();
    notifyListeners();
    if (_uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key('recent_searches'), _recent);
    } catch (_) {}
  }

  Future<void> _saveRecent(String q) async {
    _recent = [q, ..._recent.where((e) => e.toLowerCase() != q.toLowerCase())]
        .take(8)
        .toList();
    if (_uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key('recent_searches'), _recent);
    } catch (_) {}
  }

  Future<void> _saveResults() async {
    if (_uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key('last_query'), _query);
      await prefs.setString(
        _key('last_results'),
        json.encode(_results.map((b) => b.toJson()).toList()),
      );
    } catch (_) {}
  }
}
