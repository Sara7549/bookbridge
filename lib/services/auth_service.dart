import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> register({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = cred.user!;
    await user.updateDisplayName(displayName);
    // The public profile never contains the email (privacy requirement).
    await _db.collection('users').doc(user.uid).set({
      'displayName': displayName,
      'role': 'user',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> signIn({required String email, required String password}) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    await _ensureProfile(cred.user!);
  }

  /// Creates the profile document if sign-up was interrupted before it was written.
  Future<void> _ensureProfile(User user) async {
    final ref = _db.collection('users').doc(user.uid);
    final snap = await ref.get();
    if (snap.exists) return;
    final name = user.displayName?.trim() ?? '';
    await ref.set({
      'displayName': name.length >= 2 ? name : 'Reader',
      'role': 'user',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Firebase emails the user a link to choose a new password.
  Future<void> sendPasswordReset(String email) => _auth.sendPasswordResetEmail(email: email);

  Future<void> signOut() => _auth.signOut();
}
