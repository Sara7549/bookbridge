import '../models/book.dart';
import '../models/listing.dart';

String _norm(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true), ' ')
    .trim();

List<String> _words(String text) => _norm(text).split(' ').where((w) => w.isNotEmpty).toList();

/// Is this marketplace listing a copy of this book? Same ISBN, or the words of
/// the titles agree (in either direction). Sold listings never match.
bool listingMatchesBook(Listing listing, Book book) {
  if (listing.status == ListingStatus.sold) return false;
  if (book.isbn != null && listing.isbn != null && book.isbn == listing.isbn) return true;

  final bookWords = _words(book.title);
  final listingText = _norm('${listing.title} ${listing.author}');
  if (bookWords.isNotEmpty && bookWords.every((w) => listingText.contains(w))) return true;

  final listingWords = _words(listing.title);
  final bookText = _norm('${book.title} ${book.subtitle ?? ''} ${book.authors.join(' ')}');
  return listingWords.length >= 2 && listingWords.every((w) => bookText.contains(w));
}
