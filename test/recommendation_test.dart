import 'package:bookbridge/models/book.dart';
import 'package:bookbridge/models/listing.dart';
import 'package:bookbridge/services/gemini_service.dart';
import 'package:bookbridge/utils/listing_match.dart';
import 'package:flutter_test/flutter_test.dart';

Listing listing(String title, {String author = 'Someone', String? isbn, String status = 'available'}) =>
    Listing(
      id: title,
      sellerId: 's',
      sellerName: 'Seller',
      title: title,
      author: author,
      isbn: isbn,
      condition: 'good',
      price: 100,
      currency: 'EGP',
      area: 'Cairo',
      photoUrls: const [],
      status: status,
    );

void main() {
  group('parseRecommendedTitles', () {
    test('reads a JSON array', () {
      const text = '[{"title":"Dune","author":"Frank Herbert","reason":"Epic sci-fi."},'
          '{"title":"Emma","author":"Jane Austen","reason":"Classic."}]';
      final result = parseRecommendedTitles(text);
      expect(result.length, 2);
      expect(result.first.title, 'Dune');
      expect(result.first.author, 'Frank Herbert');
      expect(result.first.reason, 'Epic sci-fi.');
    });

    test('copes with code fences and a wrapping object', () {
      const text = '```json\n{"books":[{"title":"Dune","author":"Frank Herbert"}]}\n```';
      final result = parseRecommendedTitles(text);
      expect(result.length, 1);
      expect(result.first.reason, '');
    });

    test('skips entries without a title or author', () {
      const text = '[{"title":"Dune"},{"author":"X"},{"title":"Emma","author":"Jane Austen"}]';
      expect(parseRecommendedTitles(text).map((t) => t.title), ['Emma']);
    });

    test('returns nothing for garbage', () {
      expect(parseRecommendedTitles('not json'), isEmpty);
      expect(parseRecommendedTitles(''), isEmpty);
    });
  });

  group('listingMatchesBook', () {
    const book = Book(
      id: 'b',
      title: 'The Undercover Economist',
      authors: ['Tim Harford'],
      isbn: '9780195189773',
    );

    test('matches by ISBN', () {
      expect(listingMatchesBook(listing('Whatever', isbn: '9780195189773'), book), isTrue);
    });

    test('matches when the title words agree', () {
      expect(listingMatchesBook(listing('Undercover Economist, The', author: 'Tim Harford'), book),
          isTrue);
    });

    test('does not match a different book', () {
      expect(listingMatchesBook(listing('Atomic Habits', author: 'James Clear'), book), isFalse);
    });

    test('never matches a sold listing', () {
      expect(listingMatchesBook(listing('The Undercover Economist', status: 'sold'), book), isFalse);
    });
  });
}
