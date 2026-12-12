import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class ImageUploadException implements Exception {
  ImageUploadException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Picks a photo (camera or gallery) and uploads it to Cloudinary with an
/// unsigned upload preset. Only the returned https link is stored in Firestore.
class ImageUploadService {
  ImageUploadService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final ImagePicker _picker = ImagePicker();

  /// Returns null when the user cancels. Photos are shrunk before upload.
  Future<XFile?> pick(ImageSource source) {
    return _picker.pickImage(
      source: source,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 80,
    );
  }

  /// Uploads the file and returns its secure (https) URL.
  Future<String> upload(XFile file) async {
    final cloud = dotenv.isInitialized ? dotenv.maybeGet('CLOUDINARY_CLOUD_NAME') : null;
    final preset = dotenv.isInitialized ? dotenv.maybeGet('CLOUDINARY_UPLOAD_PRESET') : null;
    if (cloud == null || cloud.isEmpty || preset == null || preset.isEmpty) {
      throw ImageUploadException(
          'Image upload is not set up. Add the Cloudinary values to the .env file.');
    }

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.https('api.cloudinary.com', '/v1_1/$cloud/image/upload'),
      )
        ..fields['upload_preset'] = preset
        ..files.add(await http.MultipartFile.fromPath('file', file.path));

      final streamed = await _client.send(request).timeout(const Duration(seconds: 60));
      final res = await http.Response.fromStream(streamed);
      final body = utf8.decode(res.bodyBytes);

      // The http package does not throw on error codes, so check it ourselves.
      if (res.statusCode != 200) {
        String? reason;
        try {
          reason = (json.decode(body) as Map<String, dynamic>)['error']?['message'] as String?;
        } catch (_) {}
        throw ImageUploadException(
            'The image could not be uploaded (${res.statusCode}). ${reason ?? 'Try again.'}');
      }

      final url = (json.decode(body) as Map<String, dynamic>)['secure_url'] as String?;
      if (url == null) {
        throw ImageUploadException('The image service gave an unexpected answer. Try again.');
      }
      return url;
    } on ImageUploadException {
      rethrow;
    } on TimeoutException {
      throw ImageUploadException('The upload took too long. Check your connection and try again.');
    } on SocketException {
      throw ImageUploadException('No internet connection. Check your network and try again.');
    } on http.ClientException {
      throw ImageUploadException('No internet connection. Check your network and try again.');
    } catch (_) {
      throw ImageUploadException('Something went wrong while uploading. Please try again.');
    }
  }

  /// A small square, cropped, optimised copy of a Cloudinary image (avatars).
  static String thumbnail(String url, {int size = 200}) =>
      _transform(url, 'w_$size,h_$size,c_fill,f_auto,q_auto');

  /// A resized copy. With [height] it is cropped to fill that box; without it,
  /// the picture keeps its proportions and is limited to [width].
  static String resized(String url, {required int width, int? height}) => _transform(
        url,
        height == null
            ? 'w_$width,c_limit,f_auto,q_auto'
            : 'w_$width,h_$height,c_fill,f_auto,q_auto',
      );

  static String _transform(String url, String transformation) {
    const marker = '/upload/';
    final i = url.indexOf(marker);
    if (i == -1) return url;
    return url.replaceRange(i + marker.length, i + marker.length, '$transformation/');
  }
}
