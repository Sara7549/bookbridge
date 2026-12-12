import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../services/image_upload_service.dart';
import '../services/user_service.dart';

/// Changing the profile photo: pick, upload to Cloudinary, save the link in Firestore.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider(this._images, this._users);

  final ImageUploadService _images;
  final UserService _users;

  bool _isUploading = false;
  String? _error;

  bool get isUploading => _isUploading;
  String? get error => _error;

  /// Returns true when the photo was changed. Returns false if the user
  /// cancelled (error is null) or something failed (error has a message).
  Future<bool> changePhoto(String uid, ImageSource source) async {
    _error = null;
    try {
      final file = await _images.pick(source);
      if (file == null) return false; // cancelled

      _isUploading = true;
      notifyListeners();

      final url = await _images.upload(file);
      await _users.updatePhotoUrl(uid, url);
      return true;
    } on ImageUploadException catch (e) {
      _error = e.message;
      return false;
    } on FirebaseException {
      _error = 'Your photo was uploaded but could not be saved. Please try again.';
      return false;
    } catch (_) {
      _error = 'Could not open the camera or gallery. Check the app permissions.';
      return false;
    } finally {
      if (_isUploading) {
        _isUploading = false;
        notifyListeners();
      }
    }
  }
}
