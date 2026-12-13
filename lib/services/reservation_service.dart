import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/listing.dart';
import '../models/reservation.dart';

class ReservationException implements Exception {
  ReservationException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Reservation workflow. Every state change is a Firestore transaction that
/// updates the reservation and the listing together, so two buyers can never
/// both reserve the same book.
class ReservationService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _reservations => _db.collection('reservations');
  DocumentReference<Map<String, dynamic>> _listing(String id) => _db.collection('listings').doc(id);

  Stream<Reservation?> watchReservation(String id) {
    return _reservations.doc(id).snapshots().map((d) => d.exists ? Reservation.fromDoc(d) : null);
  }

  /// Both roles in one stream: requests I sent and requests for my books.
  Stream<ReservationsFeed> watchMine(String uid) {
    late final StreamController<ReservationsFeed> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? buyerSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sellerSub;
    var buyer = <Reservation>[];
    var seller = <Reservation>[];
    var gotBuyer = false;
    var gotSeller = false;

    void emit() {
      if (gotBuyer && gotSeller && !controller.isClosed) {
        controller.add(ReservationsFeed.ready(asBuyer: buyer, asSeller: seller));
      }
    }

    controller = StreamController<ReservationsFeed>(
      onListen: () {
        buyerSub = _reservations.where('buyerId', isEqualTo: uid).snapshots().listen((s) {
          buyer = s.docs.map(Reservation.fromDoc).toList();
          gotBuyer = true;
          emit();
        }, onError: controller.addError);
        sellerSub = _reservations.where('sellerId', isEqualTo: uid).snapshots().listen((s) {
          seller = s.docs.map(Reservation.fromDoc).toList();
          gotSeller = true;
          emit();
        }, onError: controller.addError);
      },
      onCancel: () async {
        await buyerSub?.cancel();
        await sellerSub?.cancel();
      },
    );
    return controller.stream;
  }

  /// Buyer asks to reserve an available listing.
  Future<void> request(String listingId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw ReservationException('Please sign in again.');

    final listingRef = _listing(listingId);
    final resRef = _reservations.doc();

    await _db.runTransaction((tx) async {
      final snap = await tx.get(listingRef);
      final data = snap.data();
      if (!snap.exists || data == null) {
        throw ReservationException('This listing no longer exists.');
      }
      if (data['sellerId'] == user.uid) {
        throw ReservationException('You cannot reserve your own book.');
      }
      if (data['status'] != ListingStatus.available) {
        throw ReservationException('Someone else already requested this book.');
      }

      tx.set(resRef, {
        'listingId': listingId,
        'listingTitle': data['title'],
        'sellerId': data['sellerId'],
        'sellerName': data['sellerName'],
        'buyerId': user.uid,
        'buyerName': (user.displayName?.trim().isNotEmpty ?? false) ? user.displayName : 'Reader',
        'status': ReservationStatus.pending,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(listingRef, {
        'status': ListingStatus.reservationPending,
        'activeReservationId': resRef.id,
        'reservedById': user.uid,
      });
    });
  }

  /// Seller accepts or rejects a pending request.
  Future<void> respond({
    required String listingId,
    required String reservationId,
    required bool accept,
  }) async {
    final listingRef = _listing(listingId);
    final resRef = _reservations.doc(reservationId);

    await _db.runTransaction((tx) async {
      final l = (await tx.get(listingRef)).data();
      final r = (await tx.get(resRef)).data();
      if (l == null || r == null) throw ReservationException('This request no longer exists.');
      if (l['activeReservationId'] != reservationId ||
          l['status'] != ListingStatus.reservationPending ||
          r['status'] != ReservationStatus.pending) {
        throw ReservationException('This request was already handled.');
      }

      tx.update(resRef, {
        'status': accept ? ReservationStatus.accepted : ReservationStatus.rejected,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': _uid(),
      });
      if (accept) {
        tx.update(listingRef, {'status': ListingStatus.reserved});
      } else {
        tx.update(listingRef, _freeUp());
      }
    });
  }

  /// The buyer cancels a pending or accepted request, or the seller releases
  /// an accepted reservation. The book becomes available again.
  Future<void> cancel({required String listingId, required String reservationId}) async {
    final listingRef = _listing(listingId);
    final resRef = _reservations.doc(reservationId);

    await _db.runTransaction((tx) async {
      final l = (await tx.get(listingRef)).data();
      final r = (await tx.get(resRef)).data();
      if (l == null || r == null) throw ReservationException('This reservation no longer exists.');
      final active = r['status'] == ReservationStatus.pending ||
          r['status'] == ReservationStatus.accepted;
      if (l['activeReservationId'] != reservationId || !active) {
        throw ReservationException('This reservation is already closed.');
      }

      tx.update(resRef, {
        'status': ReservationStatus.cancelled,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': _uid(),
      });
      tx.update(listingRef, _freeUp());
    });
  }

  /// Who made the change; the notification server uses it to tell the other person.
  String _uid() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw ReservationException('Please sign in again.');
    return uid;
  }

  Map<String, Object?> _freeUp() => {
        'status': ListingStatus.available,
        'activeReservationId': FieldValue.delete(),
        'reservedById': FieldValue.delete(),
      };
}
