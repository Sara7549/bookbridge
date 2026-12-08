import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';
import '../services/user_service.dart';

class AppAuthProvider extends ChangeNotifier {
  AppAuthProvider(this._auth, this._users);

  final AuthService _auth;
  final UserService _users;

  bool _isLoading = false;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<bool> signIn({required String email, required String password}) =>
      _run(() => _auth.signIn(email: email, password: password));

  Future<bool> register({
    required String displayName,
    required String email,
    required String password,
  }) =>
      _run(() => _auth.register(
            displayName: displayName,
            email: email,
            password: password,
          ));

  Future<bool> updateDisplayName(String uid, String name) =>
      _run(() => _users.updateDisplayName(uid, name));

    Future<void> signOut() async {
    _isLoading = false;
    _error = null;
    notifyListeners();
    await _auth.signOut();
  }

  /// Runs an action with a loading flag and turns errors into messages.
  Future<bool> _run(Future<void> Function() action) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } on FirebaseAuthException catch (e) {
      _error = _authMessage(e);
      return false;
    } on FirebaseException catch (e) {
      _error = e.code == 'permission-denied'
          ? 'You do not have permission to do that.'
          : (e.message ?? 'Something went wrong. Please try again.');
      return false;
    } catch (_) {
      _error = 'Something went wrong. Please try again.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  String _authMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'No internet connection. Check your network and try again.';
      default:
        return e.message ?? 'Authentication failed. Please try again.';
    }
  }
}

