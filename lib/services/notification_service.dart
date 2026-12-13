import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../navigation_keys.dart';
import '../routes.dart';

/// Push notifications (Firebase Cloud Messaging).
///
/// The phone registers its token under users/{uid}/tokens. A small server
/// (notification-server/) watches Firestore and sends the messages. Here we:
///  - ask for permission and save the token,
///  - show a banner for messages that arrive while the app is open,
///  - open the right screen when a notification is tapped.
class NotificationService {
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String? _uid;
  String? _token;
  StreamSubscription<String>? _refreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedSub;

  /// Set by the chat screen so a message for the chat you are reading
  /// does not pop up a banner.
  String? activeChatId;

  DocumentReference<Map<String, dynamic>> _tokenDoc(String uid, String token) =>
      _db.collection('users').doc(uid).collection('tokens').doc(token);

  Future<void> start(String uid) async {
    _uid = uid;
    try {
      final settings = await _fcm.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      final token = await _fcm.getToken();
      if (token != null) {
        _token = token;
        await _saveToken(uid, token);
      }

      // The token can change; keep Firestore up to date.
      _refreshSub = _fcm.onTokenRefresh.listen((t) {
        _token = t;
        _saveToken(uid, t);
      });

      // App is open: the system shows nothing, so we show a banner.
      _foregroundSub = FirebaseMessaging.onMessage.listen(_onForeground);

      // App was in the background and the notification was tapped.
      _openedSub = FirebaseMessaging.onMessageOpenedApp.listen(_open);

      // App was closed and the notification started it.
      final initial = await _fcm.getInitialMessage();
      if (initial != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _open(initial));
      }
    } catch (_) {
      // Notifications are a bonus; never block the app because of them.
    }
  }

  void stop() {
    _refreshSub?.cancel();
    _foregroundSub?.cancel();
    _openedSub?.cancel();
    _refreshSub = null;
    _foregroundSub = null;
    _openedSub = null;
  }

  /// Called before signing out, so this phone stops receiving the
  /// previous account's notifications.
  Future<void> unregister() async {
    final uid = _uid;
    final token = _token;
    stop();
    _uid = null;
    _token = null;
    if (uid != null && token != null) {
      await _tokenDoc(uid, token).delete();
    }
  }

  Future<void> _saveToken(String uid, String token) async {
    await _tokenDoc(uid, token).set({
      'createdAt': FieldValue.serverTimestamp(),
      'platform': 'android',
    }, SetOptions(merge: true));
  }

  void _onForeground(RemoteMessage message) {
    final data = message.data;
    if (data['type'] == 'chat' && data['reservationId'] == activeChatId) return;

    final n = message.notification;
    final text = [n?.title, n?.body].whereType<String>().join('\n');
    if (text.isEmpty) return;

    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text, maxLines: 3, overflow: TextOverflow.ellipsis),
          duration: const Duration(seconds: 6),
          persist: false, // newer Flutter keeps snack bars with an action on screen otherwise
          action: SnackBarAction(label: 'View', onPressed: () => _open(message)),
        ),
      );
  }

  /// Opens the screen that the notification is about.
  void _open(RemoteMessage message) {
    final nav = navigatorKey.currentState;
    if (nav == null) return;

    final data = message.data;
    final reservationId = data['reservationId'] as String?;
    final listingId = data['listingId'] as String?;

    if (data['type'] == 'chat' && reservationId != null && reservationId.isNotEmpty) {
      nav.pushNamed(AppRoutes.chat, arguments: reservationId);
    } else if (listingId != null && listingId.isNotEmpty) {
      nav.pushNamed(AppRoutes.listingDetail, arguments: listingId);
    }
  }
}
