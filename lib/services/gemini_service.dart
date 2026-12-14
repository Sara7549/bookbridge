import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import '../models/recommendation.dart';

/// Reads the model's answer to "recommend books": a JSON array of
/// {title, author, reason}. Anything unreadable is skipped.
List<RecommendedTitle> parseRecommendedTitles(String modelText) {
  final cleaned = modelText.replaceAll(RegExp(r'```(?:json)?'), '').trim();
  if (cleaned.isEmpty) return const [];

  Object? decoded;
  try {
    decoded = json.decode(cleaned);
  } catch (_) {
    return const [];
  }

  // Accept {"books": [...]} as well as a bare array.
  if (decoded is Map<String, dynamic>) {
    final lists = decoded.values.whereType<List>();
    decoded = lists.isEmpty ? null : lists.first;
  }
  if (decoded is! List) return const [];

  String? clean(Object? v) {
    final t = (v as String?)?.trim();
    return (t == null || t.isEmpty || t.toLowerCase() == 'null') ? null : t;
  }

  final result = <RecommendedTitle>[];
  for (final item in decoded.whereType<Map<String, dynamic>>()) {
    final title = clean(item['title']);
    final author = clean(item['author']);
    if (title == null || author == null) continue;
    result.add(RecommendedTitle(title: title, author: author, reason: clean(item['reason']) ?? ''));
  }
  return result;
}

/// What the model read on the cover.
class CoverGuess {
  const CoverGuess(this.title, this.author);

  final String title;
  final String? author;

  /// Shown to the user in the editable box.
  String get searchText => author == null ? title : '$title $author';

  /// Google Books searches to try, from the most exact to the most forgiving.
  List<String> get queries {
    final t = title.replaceAll('"', '');
    final a = author?.replaceAll('"', '');
    return [
      if (a != null) 'intitle:"$t" inauthor:"$a"',
      'intitle:"$t"',
      searchText,
    ];
  }
}

class GeminiException implements Exception {
  GeminiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Talks to Google's Gemini models: reads a book cover from a photo, and
/// suggests books. Needs GEMINI_API_KEY in the .env file.
class GeminiService {
  GeminiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _defaultModel = 'gemini-3.8-flash';

  // Tried in order when the first model is busy or unavailable. Override them
  // with GEMINI_FALLBACK_MODELS in .env (model names separated by commas).
  static const _fallbackModels = ['gemini-flash-latest', 'gemini-3.5-flash', 'gemini-3.1-flash-lite'];

  // Values are trimmed: a stray space or line break in .env would otherwise break the request.
  String? get _key => dotenv.isInitialized ? dotenv.maybeGet('GEMINI_API_KEY')?.trim() : null;

  bool get isConfigured => (_key ?? '').isNotEmpty;

  String get _model {
    final m = dotenv.isInitialized ? dotenv.maybeGet('GEMINI_MODEL')?.trim() : null;
    return (m == null || m.isEmpty) ? _defaultModel : m;
  }

  /// The configured model first, then the fallbacks (without repeats).
  List<String> get _models {
    final extra = dotenv.isInitialized ? dotenv.maybeGet('GEMINI_FALLBACK_MODELS') : null;
    final fallbacks = (extra == null || extra.trim().isEmpty)
        ? _fallbackModels
        : extra.split(',').map((m) => m.trim()).where((m) => m.isNotEmpty).toList();
    return <String>{_model, ...fallbacks}.toList();
  }

  // ----------------------------------------------------------------- cover

  /// Returns the title and author read on the cover, or null if the model
  /// cannot tell which book it is.
  Future<CoverGuess?> identifyCover(String imagePath) async {
    final lower = imagePath.toLowerCase();
    final mime = lower.endsWith('.png')
        ? 'image/png'
        : lower.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';

    try {
      final bytes = await File(imagePath).readAsBytes();
      final answer = await _generate({
        'contents': [
          {
            'parts': [
              {
                'inline_data': {'mime_type': mime, 'data': base64Encode(bytes)},
              },
              {
                'text': 'This is a photo of the cover of a book. Identify the book from the '
                    'title and author printed on the cover. Reply with JSON only, in the form '
                    '{"title": "...", "author": "..."}. Use null for anything you cannot read '
                    'or are not sure about. Do not guess.',
              },
            ],
          },
        ],
        'generationConfig': {'responseMimeType': 'application/json', 'temperature': 0},
      });
      return _parseCover(answer);
    } on GeminiException {
      rethrow;
    } catch (_) {
      throw GeminiException('the AI answer could not be read');
    }
  }

  CoverGuess? _parseCover(String text) {
    final cleaned = text.replaceAll(RegExp(r'```(?:json)?'), '').trim();
    if (cleaned.isEmpty) return null;

    final answer = json.decode(cleaned);
    if (answer is! Map<String, dynamic>) return null;

    String? clean(Object? v) {
      final s = (v as String?)?.trim();
      return (s == null || s.isEmpty || s.toLowerCase() == 'null') ? null : s;
    }

    final title = clean(answer['title']);
    if (title == null) return null;
    return CoverGuess(title, clean(answer['author']));
  }

  // -------------------------------------------------------- recommendations

  /// Suggests books for a reader from their interests and recent searches.
  Future<List<RecommendedTitle>> recommend({
    required List<String> genres,
    required String about,
    required List<String> recentSearches,
  }) async {
    final lines = <String>[
      if (genres.isNotEmpty) 'Favourite genres: ${genres.join(', ')}.',
      if (about.trim().isNotEmpty) 'In their own words: ${about.trim()}',
      if (recentSearches.isNotEmpty)
        'Books and topics they searched for recently: ${recentSearches.join('; ')}.',
    ];
    final prompt = 'You recommend books to a reader of a secondhand book app.\n'
        '${lines.join('\n')}\n'
        'Suggest 8 real, published books this reader would probably enjoy. Mix well-known '
        'books with a few less obvious ones. Do not suggest books that match their recent '
        'searches. Reply with JSON only: an array of objects in the form '
        '{"title": "...", "author": "...", "reason": "one short sentence about why it fits"}.';

    try {
      final text = await _generate({
        'contents': [
          {
            'parts': [
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': {'responseMimeType': 'application/json', 'temperature': 0.8},
      });
      return parseRecommendedTitles(text);
    } on GeminiException {
      rethrow;
    } catch (_) {
      throw GeminiException('the AI answer could not be read');
    }
  }

  // ----------------------------------------------------------------- shared

  /// Sends the request and returns the model's text answer. If a model is
  /// busy (503), out of quota (429), failing (5xx) or missing (404), the next
  /// model is tried, so a busy model does not stop the feature.
  Future<String> _generate(Map<String, dynamic> body) async {
    final key = _key;
    if (key == null || key.isEmpty) throw GeminiException('the AI key is not set up');

    var lastError = 'the AI service is not available';

    for (final model in _models) {
      try {
        final res = await _client
            .post(
              Uri.https('generativelanguage.googleapis.com', '/v1beta/models/$model:generateContent'),
              headers: {'Content-Type': 'application/json', 'x-goog-api-key': key},
              body: json.encode(body),
            )
            .timeout(const Duration(seconds: 30));

        if (res.statusCode == 200) return _textOf(utf8.decode(res.bodyBytes));

        final detail = _apiMessage(res.bodyBytes);

        // A bad key or a bad request will not be fixed by another model.
        if (res.statusCode == 400 || res.statusCode == 403) {
          throw GeminiException('the AI key or request was rejected (${res.statusCode})$detail');
        }

        lastError = res.statusCode == 429
            ? 'the free AI quota is used up for now'
            : res.statusCode == 503
                ? 'the AI service is busy right now (503)'
                : 'the AI model $model returned error ${res.statusCode}$detail';
        // ...and try the next model.
      } on GeminiException {
        rethrow;
      } on TimeoutException {
        lastError = 'the AI took too long to answer';
      } on SocketException {
        throw GeminiException('there is no internet connection');
      } on http.ClientException {
        throw GeminiException('there is no internet connection');
      }
    }
    throw GeminiException(lastError);
  }

  /// The reason Google gives for an error, shortened (": ..." or an empty string).
  String _apiMessage(List<int> bodyBytes) {
    try {
      final data = json.decode(utf8.decode(bodyBytes)) as Map<String, dynamic>;
      final message = (data['error'] as Map<String, dynamic>?)?['message'] as String?;
      if (message == null || message.isEmpty) return '';
      return ': ${message.length > 120 ? '${message.substring(0, 120)}...' : message}';
    } catch (_) {
      return '';
    }
  }

  /// Joins the text parts of the first answer (skipping any "thinking" parts).
  String _textOf(String responseBody) {
    final data = json.decode(responseBody) as Map<String, dynamic>;
    final candidates = data['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) return '';
    final parts = (candidates.first as Map<String, dynamic>)['content']?['parts'] as List?;
    if (parts == null) return '';
    return parts
        .whereType<Map<String, dynamic>>()
        .where((p) => p['thought'] != true)
        .map((p) => (p['text'] as String?) ?? '')
        .join();
  }
}
