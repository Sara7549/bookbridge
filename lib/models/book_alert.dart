import 'package:cloud_firestore/cloud_firestore.dart';

/// "Tell me when this book is listed."
class BookAlert {
  const BookAlert({required this.id, required this.query, this.isbn, this.createdAt});

  final String id;
  final String query;
  final String? isbn;
  final DateTime? createdAt;

  factory BookAlert.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return BookAlert(
      id: doc.id,
      query: (d['query'] as String?) ?? '',
      isbn: d['isbn'] as String?,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
