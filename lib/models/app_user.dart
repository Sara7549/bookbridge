import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  final String uid;
  final String displayName;
  final String? photoUrl;
  final String role; // 'user' or 'moderator'
  final DateTime? createdAt;

  const AppUser({
    required this.uid,
    required this.displayName,
    this.photoUrl,
    this.role = 'user',
    this.createdAt,
  });

  bool get isModerator => role == 'moderator';

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return AppUser(
      uid: doc.id,
      displayName: (data['displayName'] as String?) ?? 'Reader',
      photoUrl: data['photoUrl'] as String?,
      role: (data['role'] as String?) ?? 'user',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
