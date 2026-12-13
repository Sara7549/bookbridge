import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/chat_message.dart';

class ChatException implements Exception {
  ChatException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Messages live under their reservation: reservations/{id}/messages/{id}.
/// Only the buyer and the seller of that reservation can read or write them.
class ChatService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _messages(String reservationId) =>
      _db.collection('reservations').doc(reservationId).collection('messages');

  /// Newest first; the screen shows the list reversed so the newest is at the bottom.
  Stream<List<ChatMessage>> watchMessages(String reservationId) {
    return _messages(reservationId)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => snap.docs.map(ChatMessage.fromDoc).toList());
  }

  Future<void> send(String reservationId, String text) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw ChatException('Please sign in again.');
    await _messages(reservationId).add({
      'senderId': user.uid,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
