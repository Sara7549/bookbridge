import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import '../models/book.dart';

class BooksException implements Exception {
  BooksException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Google Books REST API.
class BooksService {
  BooksService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// [language] is a two-letter code such as 'en' or 'ar'; null means any language.
  Future<List<Book>> search(String query, {String? language}) async {
    final key = dotenv.isInitialized ? dotenv.maybeGet('GOOGLE_BOOKS_API_KEY') : null;

    final uri = Uri.https('www.googleapis.com', '/books/v1/volumes', {
      'q': query,
      // Ask for more results when filtering, because some will be dropped below.
      'maxResults': language == null ? '20' : '40',
      'printType': 'books',
      if (language != null) 'langRestrict': language,
      if (key != null && key.isNotEmpty) 'key': key,
    });

    try {
      final res = await _client.get(uri).timeout(const Duration(seconds: 15));

      // The http package does not throw on error codes, so check it ourselves.
      if (res.statusCode == 429) {
        throw BooksException('Too many searches right now. Wait a minute and try again.');
      }
      if (res.statusCode == 400 || res.statusCode == 403) {
        throw BooksException(
            'The book service rejected the request (${res.statusCode}). Check the API key.');
      }
      if (res.statusCode != 200) {
        throw BooksException(
            'The book service returned an error (${res.statusCode}). Try again later.');
      }

      // Decode the raw bytes as UTF-8 so every language displays correctly.
      final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final items = (data['items'] as List?) ?? [];
      return items
          .whereType<Map<String, dynamic>>()
          .map(Book.fromApi)
          .where((b) => b.id.isNotEmpty)
          // Google's language setting is only a hint, so enforce it here.
          .where((b) => language == null || b.language == language)
          .toList();
    } on BooksException {
      rethrow;
    } on TimeoutException {
      throw BooksException('The search took too long. Check your connection and try again.');
    } on SocketException {
      throw BooksException('No internet connection. Check your network and try again.');
    } on http.ClientException {
      throw BooksException('No internet connection. Check your network and try again.');
    } catch (_) {
      throw BooksException('Something went wrong while searching. Please try again.');
    }
  }
}