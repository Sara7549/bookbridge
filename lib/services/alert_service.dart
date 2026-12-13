import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/book_alert.dart';

class AlertException implements Exception {
  AlertException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Book alerts live in users/{uid}/bookAlerts and are private to their owner.
/// The notification server checks every new listing against them.
class AlertService {
  static const maxAlerts = 10;

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String _uid() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw AlertException('Please sign in again.');
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('bookAlerts');

  Stream<List<BookAlert>> watchAlerts() {
    return _col(_uid())
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map(BookAlert.fromDoc).toList());
  }

  /// The same book gives the same id, so asking twice does not create a duplicate.
  String _idFor(String query, String? isbn) {
    if (isbn != null && isbn.isNotEmpty) return 'isbn-$isbn';
    var id = query
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (id.length > 60) id = id.substring(0, 60);
    return id;
  }

  Future<void> add({required String query, String? isbn}) async {
    final uid = _uid();
    var text = query.trim();
    if (text.length < 2) throw AlertException('Type at least 2 letters to set an alert.');
    if (text.length > 80) text = text.substring(0, 80);

    final id = _idFor(text, isbn);
    if (id.isEmpty) throw AlertException('Type a title or author to set an alert.');

    final ref = _col(uid).doc(id);
    final existing = await ref.get();
    if (!existing.exists) {
      final count = (await _col(uid).count().get()).count ?? 0;
      if (count >= maxAlerts) {
        throw AlertException('You can have up to $maxAlerts alerts. Remove one first.');
      }
    }

    await ref.set({
      'query': text,
      if (isbn != null && isbn.isNotEmpty) 'isbn': isbn,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> remove(String id) => _col(_uid()).doc(id).delete();
}
