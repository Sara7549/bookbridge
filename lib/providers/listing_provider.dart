import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../services/image_upload_service.dart';
import '../services/listing_service.dart';

/// Actions on listings: publish (upload photos, then save), mark sold, delete.
/// The live list itself comes from a StreamProvider in AuthGate.
class ListingProvider extends ChangeNotifier {
  ListingProvider(this._listings, this._images);

  final ListingService _listings;
  final ImageUploadService _images;

  bool _isBusy = false;
  String? _status; // progress text while publishing
  String? _error;

  bool get isBusy => _isBusy;
  String? get status => _status;
  String? get error => _error;

  Future<bool> createListing({
    required String sellerId,
    required String sellerName,
    required String title,
    required String author,
    String? edition,
    String? isbn,
    required String condition,
    required double price,
    required String area,
    String? description,
    required List<XFile> photos,
  }) {
    return _run(() async {
      final urls = <String>[];
      for (var i = 0; i < photos.length; i++) {
        _status = 'Uploading photo ${i + 1} of ${photos.length}...';
        notifyListeners();
        urls.add(await _images.upload(photos[i]));
      }
      _status = 'Publishing...';
      notifyListeners();
      await _listings.create(
        sellerId: sellerId,
        sellerName: sellerName,
        title: title,
        author: author,
        edition: edition,
        isbn: isbn,
        condition: condition,
        price: price,
        area: area,
        description: description,
        photoUrls: urls,
      );
    });
  }

  Future<bool> markSold(String id) => _run(() => _listings.markSold(id));

  Future<bool> deleteListing(String id) => _run(() => _listings.delete(id));

  Future<bool> _run(Future<void> Function() action) async {
    _isBusy = true;
    _error = null;
    _status = null;
    notifyListeners();
    try {
      await action().timeout(const Duration(seconds: 90));
      return true;
    } on ImageUploadException catch (e) {
      _error = e.message;
      return false;
    } on ListingException catch (e) {
      _error = e.message;
      return false;
    } on FirebaseException catch (e) {
      _error = e.code == 'permission-denied'
          ? 'You do not have permission to do that.'
          : e.code == 'unavailable'
              ? 'No connection. Check your internet and try again.'
              : 'Could not save to the database. Please try again.';
      return false;
    } catch (_) {
      _error = 'Something went wrong. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      _status = null;
      notifyListeners();
    }
  }
}
