import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';

class UserService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Live profile document; emits null if the document does not exist yet.
  Stream<AppUser?> watchUser(String uid) {
    return _db.collection('users').doc(uid).snapshots().map(
          (doc) => doc.exists ? AppUser.fromDoc(doc) : null,
        );
  }

  Future<void> updateDisplayName(String uid, String name) async {
    await _db.collection('users').doc(uid).update({'displayName': name});
    await FirebaseAuth.instance.currentUser?.updateDisplayName(name);
  }

  Future<void> updatePhotoUrl(String uid, String url) async {
    await _db.collection('users').doc(uid).update({'photoUrl': url});
  }
}
