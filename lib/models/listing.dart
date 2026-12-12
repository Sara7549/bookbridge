import 'package:cloud_firestore/cloud_firestore.dart';

class ListingStatus {
  static const available = 'available';
  static const reservationPending = 'reservation_pending';
  static const reserved = 'reserved';
  static const sold = 'sold';

  static String label(String status) {
    switch (status) {
      case available:
        return 'Available';
      case reservationPending:
        return 'Reservation pending';
      case reserved:
        return 'Reserved';
      case sold:
        return 'Sold';
      default:
        return status;
    }
  }
}

class ListingCondition {
  static const values = ['new', 'like_new', 'good', 'fair'];

  static String label(String c) {
    switch (c) {
      case 'new':
        return 'New';
      case 'like_new':
        return 'Like new';
      case 'good':
        return 'Good';
      case 'fair':
        return 'Fair';
      default:
        return c;
    }
  }
}

class Listing {
  const Listing({
    required this.id,
    required this.sellerId,
    required this.sellerName,
    required this.title,
    required this.author,
    required this.condition,
    required this.price,
    required this.currency,
    required this.area,
    required this.photoUrls,
    required this.status,
    this.edition,
    this.isbn,
    this.description,
    this.activeReservationId,
    this.reservedById,
    this.createdAt,
  });

  final String id;
  final String sellerId;
  final String sellerName;
  final String title;
  final String author;
  final String? edition;
  final String? isbn;
  final String condition;
  final num price;
  final String currency;
  final String area; // approximate area only, never an exact address
  final String? description;
  final List<String> photoUrls;
  final String status;

  /// Set while a reservation is pending or accepted (and kept after the sale).
  final String? activeReservationId;
  final String? reservedById;
  final DateTime? createdAt;

  bool get isAvailable => status == ListingStatus.available;

  String get priceText {
    final p = price % 1 == 0 ? price.toInt().toString() : price.toStringAsFixed(2);
    return '$currency $p';
  }

  factory Listing.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Listing(
      id: doc.id,
      sellerId: (d['sellerId'] as String?) ?? '',
      sellerName: (d['sellerName'] as String?) ?? 'Reader',
      title: (d['title'] as String?) ?? 'Untitled',
      author: (d['author'] as String?) ?? '',
      edition: d['edition'] as String?,
      isbn: d['isbn'] as String?,
      condition: (d['condition'] as String?) ?? 'good',
      price: (d['price'] as num?) ?? 0,
      currency: (d['currency'] as String?) ?? 'EGP',
      area: (d['area'] as String?) ?? '',
      description: d['description'] as String?,
      photoUrls: ((d['photoUrls'] as List?) ?? []).whereType<String>().toList(),
      status: (d['status'] as String?) ?? ListingStatus.available,
      activeReservationId: d['activeReservationId'] as String?,
      reservedById: d['reservedById'] as String?,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

enum FeedStatus { loading, ready, error }

/// What the live listings stream provides: loading, the list, or an error.
class ListingsFeed {
  const ListingsFeed.loading()
      : status = FeedStatus.loading,
        items = const [];
  const ListingsFeed.error()
      : status = FeedStatus.error,
        items = const [];
  const ListingsFeed.ready(this.items) : status = FeedStatus.ready;

  final FeedStatus status;
  final List<Listing> items;
}
