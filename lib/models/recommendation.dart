import 'book.dart';

/// A suggestion as the AI wrote it, before it is checked against Google Books.
class RecommendedTitle {
  const RecommendedTitle({required this.title, required this.author, required this.reason});

  final String title;
  final String author;
  final String reason;
}

/// A suggestion that exists in Google Books, with the reason it was picked.
class Recommendation {
  const Recommendation({required this.book, required this.reason});

  final Book book;
  final String reason;

  Map<String, dynamic> toJson() => {'book': book.toJson(), 'reason': reason};

  factory Recommendation.fromJson(Map<String, dynamic> j) => Recommendation(
        book: Book.fromJson(j['book'] as Map<String, dynamic>),
        reason: (j['reason'] as String?) ?? '',
      );
}
