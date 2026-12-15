import 'package:bookbridge/models/book.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final apiJson = <String, dynamic>{
    'id': 'abc123',
    'volumeInfo': {
      'title': 'Atomic Habits',
      'subtitle': 'An Easy Way to Build Good Habits',
      'authors': ['James Clear'],
      'publisher': 'Avery',
      'publishedDate': '2018-10-16',
      'description': '<p>Tiny changes &amp; big results</p>Second line',
      'pageCount': 320,
      'language': 'en',
      'categories': ['Self-Help'],
      'industryIdentifiers': [
        {'type': 'ISBN_10', 'identifier': '0735211299'},
        {'type': 'ISBN_13', 'identifier': '9780735211292'},
      ],
      'imageLinks': {'thumbnail': 'http://books.google.com/cover.jpg'},
      'previewLink': 'http://books.google.com/preview',
    },
    'saleInfo': {'buyLink': 'http://store.example/buy'},
    'accessInfo': {'viewability': 'PARTIAL', 'webReaderLink': 'http://reader.example'},
  };

  group('Book.fromApi', () {
    test('reads the main fields', () {
      final book = Book.fromApi(apiJson);
      expect(book.id, 'abc123');
      expect(book.title, 'Atomic Habits');
      expect(book.authorsText, 'James Clear');
      expect(book.pageCount, 320);
      expect(book.categories, ['Self-Help']);
    });

    test('prefers the ISBN-13', () {
      expect(Book.fromApi(apiJson).isbn, '9780735211292');
    });

    test('turns http links into https', () {
      final book = Book.fromApi(apiJson);
      expect(book.thumbnailUrl, startsWith('https://'));
      expect(book.buyLink, startsWith('https://'));
      expect(book.webReaderLink, startsWith('https://'));
    });

    test('removes HTML from the description', () {
      expect(Book.fromApi(apiJson).description, 'Tiny changes & big results\nSecond line');
    });

    test('copes with a nearly empty record', () {
      final book = Book.fromApi({'id': 'x'});
      expect(book.title, 'Untitled');
      expect(book.authorsText, 'Unknown author');
      expect(book.hasPreview, isFalse);
    });
  });

  group('Book cache', () {
    test('survives a round trip through JSON', () {
      final original = Book.fromApi(apiJson);
      final copy = Book.fromJson(original.toJson());
      expect(copy.id, original.id);
      expect(copy.title, original.title);
      expect(copy.isbn, original.isbn);
      expect(copy.authors, original.authors);
      expect(copy.description, original.description);
    });
  });

  group('hasPreview', () {
    test('is false when no pages can be viewed', () {
      const book = Book(id: '1', title: 'T', viewability: 'NO_PAGES', previewLink: 'https://x');
      expect(book.hasPreview, isFalse);
    });

    test('is true when a preview exists', () {
      const book = Book(id: '1', title: 'T', viewability: 'PARTIAL', previewLink: 'https://x');
      expect(book.hasPreview, isTrue);
    });
  });
}
