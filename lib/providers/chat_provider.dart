import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../services/chat_service.dart';

/// Sending chat messages. The message list itself is a live stream in the chat screen.
class ChatProvider extends ChangeNotifier {
  ChatProvider(this._service);

  final ChatService _service;

  bool _isSending = false;
  String? _error;

  bool get isSending => _isSending;
  String? get error => _error;

  Future<bool> send(String reservationId, String text) async {
    _isSending = true;
    _error = null;
    notifyListeners();
    try {
      await _service.send(reservationId, text).timeout(const Duration(seconds: 10));
      return true;
    } on TimeoutException {
      // Offline: Firestore keeps the message and sends it when the connection
      // is back, so it counts as sent (the bubble shows "Sending...").
      return true;
    } on ChatException catch (e) {
      _error = e.message;
      return false;
    } on FirebaseException catch (e) {
      _error = e.code == 'permission-denied'
          ? 'This chat is closed, so the message was not sent.'
          : 'Could not send the message. Please try again.';
      return false;
    } catch (_) {
      _error = 'Could not send the message. Please try again.';
      return false;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }
}
