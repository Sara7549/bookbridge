/// A book returned by the Google Books API (or restored from the local cache).
class Book {
  const Book({
    required this.id,
    required this.title,
    this.subtitle,
    this.authors = const [],
    this.description = '',
    this.thumbnailUrl,
    this.publisher,
    this.publishedDate,
    this.language,
    this.isbn,
    this.categories = const [],
    this.pageCount,
    this.previewLink,
    this.infoLink,
    this.buyLink,
    this.webReaderLink,
    this.viewability,
  });

  final String id;
  final String title;
  final String? subtitle;
  final List<String> authors;
  final String description; // plain text (HTML already removed)
  final String? thumbnailUrl;
  final String? publisher;
  final String? publishedDate;
  final String? language;
  final String? isbn;
  final List<String> categories;
  final int? pageCount;
  final String? previewLink;
  final String? infoLink;
  final String? buyLink;
  final String? webReaderLink;
  final String? viewability; // ALL_PAGES, PARTIAL, NO_PAGES, ...

  String get authorsText => authors.isEmpty ? 'Unknown author' : authors.join(', ');

  /// True when Google offers at least a preview of the book's pages.
  bool get hasPreview =>
      viewability != null &&
      viewability != 'NO_PAGES' &&
      (webReaderLink != null || previewLink != null);

  factory Book.fromApi(Map<String, dynamic> json) {
    final info = (json['volumeInfo'] as Map<String, dynamic>?) ?? {};
    final sale = (json['saleInfo'] as Map<String, dynamic>?) ?? {};
    final access = (json['accessInfo'] as Map<String, dynamic>?) ?? {};
    final images = (info['imageLinks'] as Map<String, dynamic>?) ?? {};

    String? isbn;
    final ids = info['industryIdentifiers'];
    if (ids is List) {
      for (final e in ids.whereType<Map<String, dynamic>>()) {
        if (e['type'] == 'ISBN_13') isbn = e['identifier'] as String?;
      }
      if (isbn == null) {
        for (final e in ids.whereType<Map<String, dynamic>>()) {
          if (e['type'] == 'ISBN_10') isbn = e['identifier'] as String?;
        }
      }
    }

    return Book(
      id: (json['id'] as String?) ?? '',
      title: (info['title'] as String?) ?? 'Untitled',
      subtitle: info['subtitle'] as String?,
      authors: ((info['authors'] as List?) ?? []).whereType<String>().toList(),
      description: _stripHtml(info['description'] as String?),
      thumbnailUrl: _https((images['thumbnail'] ?? images['smallThumbnail']) as String?),
      publisher: info['publisher'] as String?,
      publishedDate: info['publishedDate'] as String?,
      language: info['language'] as String?,
      isbn: isbn,
      categories: ((info['categories'] as List?) ?? []).whereType<String>().toList(),
      pageCount: info['pageCount'] as int?,
      previewLink: _https(info['previewLink'] as String?),
      infoLink: _https(info['infoLink'] as String?),
      buyLink: _https(sale['buyLink'] as String?),
      webReaderLink: _https(access['webReaderLink'] as String?),
      viewability: access['viewability'] as String?,
    );
  }

  // Flat JSON used only for the local cache.
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'authors': authors,
        'description': description,
        'thumbnailUrl': thumbnailUrl,
        'publisher': publisher,
        'publishedDate': publishedDate,
        'language': language,
        'isbn': isbn,
        'categories': categories,
        'pageCount': pageCount,
        'previewLink': previewLink,
        'infoLink': infoLink,
        'buyLink': buyLink,
        'webReaderLink': webReaderLink,
        'viewability': viewability,
      };

  factory Book.fromJson(Map<String, dynamic> j) => Book(
        id: (j['id'] as String?) ?? '',
        title: (j['title'] as String?) ?? 'Untitled',
        subtitle: j['subtitle'] as String?,
        authors: ((j['authors'] as List?) ?? []).whereType<String>().toList(),
        description: (j['description'] as String?) ?? '',
        thumbnailUrl: j['thumbnailUrl'] as String?,
        publisher: j['publisher'] as String?,
        publishedDate: j['publishedDate'] as String?,
        language: j['language'] as String?,
        isbn: j['isbn'] as String?,
        categories: ((j['categories'] as List?) ?? []).whereType<String>().toList(),
        pageCount: j['pageCount'] as int?,
        previewLink: j['previewLink'] as String?,
        infoLink: j['infoLink'] as String?,
        buyLink: j['buyLink'] as String?,
        webReaderLink: j['webReaderLink'] as String?,
        viewability: j['viewability'] as String?,
      );

  static String? _https(String? url) => url?.replaceFirst('http://', 'https://');

  /// The API returns descriptions as simple HTML (b, i, br, p tags).
  static String _stripHtml(String? html) {
    if (html == null) return '';
    var t = html
        .replaceAll(RegExp(r'<br\s*/?>|</p>|</li>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&#x27;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&');
    t = t.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
    return t;
  }
}
