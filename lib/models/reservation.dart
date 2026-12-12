import 'package:cloud_firestore/cloud_firestore.dart';

import 'listing.dart';

class ReservationStatus {
  static const pending = 'pending';
  static const accepted = 'accepted';
  static const rejected = 'rejected';
  static const cancelled = 'cancelled';
  static const completed = 'completed';

  static String label(String status) {
    switch (status) {
      case pending:
        return 'Pending';
      case accepted:
        return 'Accepted';
      case rejected:
        return 'Rejected';
      case cancelled:
        return 'Cancelled';
      case completed:
        return 'Completed';
      default:
        return status;
    }
  }
}

class Reservation {
  const Reservation({
    required this.id,
    required this.listingId,
    required this.listingTitle,
    required this.sellerId,
    required this.sellerName,
    required this.buyerId,
    required this.buyerName,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String listingId;
  final String listingTitle;
  final String sellerId;
  final String sellerName;
  final String buyerId;
  final String buyerName;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory Reservation.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Reservation(
      id: doc.id,
      listingId: (d['listingId'] as String?) ?? '',
      listingTitle: (d['listingTitle'] as String?) ?? 'Book',
      sellerId: (d['sellerId'] as String?) ?? '',
      sellerName: (d['sellerName'] as String?) ?? 'Seller',
      buyerId: (d['buyerId'] as String?) ?? '',
      buyerName: (d['buyerName'] as String?) ?? 'Buyer',
      status: (d['status'] as String?) ?? ReservationStatus.pending,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// All of the signed-in user's reservations, in both roles.
class ReservationsFeed {
  const ReservationsFeed.loading()
      : status = FeedStatus.loading,
        asBuyer = const [],
        asSeller = const [];
  const ReservationsFeed.error()
      : status = FeedStatus.error,
        asBuyer = const [],
        asSeller = const [];
  const ReservationsFeed.ready({required this.asBuyer, required this.asSeller})
      : status = FeedStatus.ready;

  final FeedStatus status;
  final List<Reservation> asBuyer; // requests I sent
  final List<Reservation> asSeller; // requests for my books

  int get pendingForSeller =>
      asSeller.where((r) => r.status == ReservationStatus.pending).length;
}
