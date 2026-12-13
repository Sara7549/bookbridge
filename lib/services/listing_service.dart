import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/listing.dart';
import '../models/reservation.dart';

class ListingException implements Exception {
  ListingException(this.message);
  final String message;

  @override
  String toString() => message;
}

class ListingService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col => _db.collection('listings');

  /// Live feed, newest first. No filters in the query, so no composite index
  /// is needed; the app filters the list itself.
  Stream<ListingsFeed> watchFeed() {
    return _col
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => ListingsFeed.ready(snap.docs.map(Listing.fromDoc).toList()));
  }

  /// Live single listing; emits null if it was deleted.
  Stream<Listing?> watchListing(String id) {
    return _col.doc(id).snapshots().map((d) => d.exists ? Listing.fromDoc(d) : null);
  }

  Future<void> create({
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
    required List<String> photoUrls,
  }) async {
    await _col.add({
      'sellerId': sellerId,
      'sellerName': sellerName,
      'title': title,
      'author': author,
      if (edition != null) 'edition': edition,
      if (isbn != null) 'isbn': isbn,
      'condition': condition,
      'price': price,
      'currency': 'EGP',
      'area': area,
      if (description != null) 'description': description,
      'photoUrls': photoUrls,
      'status': ListingStatus.available,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Seller marks the book as sold. If it was reserved, the accepted
  /// reservation is completed in the same transaction.
  Future<void> markSold(String id) async {
    final listingRef = _col.doc(id);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(listingRef);
      final data = snap.data();
      if (!snap.exists || data == null) {
        throw ListingException('This listing no longer exists.');
      }

      final status = data['status'];
      if (status == ListingStatus.available) {
        tx.update(listingRef, {'status': ListingStatus.sold});
      } else if (status == ListingStatus.reserved) {
        final rid = data['activeReservationId'] as String?;
        if (rid == null) throw ListingException('The reservation could not be found.');
        tx.update(_db.collection('reservations').doc(rid), {
          'status': ReservationStatus.completed,
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': FirebaseAuth.instance.currentUser?.uid,
        });
        tx.update(listingRef, {'status': ListingStatus.sold});
      } else if (status == ListingStatus.reservationPending) {
        throw ListingException('Accept or reject the reservation request first.');
      } else {
        throw ListingException('This book is already marked as sold.');
      }
    });
  }

  Future<void> delete(String id) => _col.doc(id).delete();
}
