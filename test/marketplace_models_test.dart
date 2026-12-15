import 'package:bookbridge/models/listing.dart';
import 'package:bookbridge/models/reservation.dart';
import 'package:flutter_test/flutter_test.dart';

Listing listing({num price = 300, String status = ListingStatus.available}) => Listing(
      id: 'l1',
      sellerId: 's1',
      sellerName: 'Seller',
      title: 'Atomic Habits',
      author: 'James Clear',
      condition: 'good',
      price: price,
      currency: 'EGP',
      area: 'Shorouk, Cairo',
      photoUrls: const ['https://res.cloudinary.com/x/image/upload/a.jpg'],
      status: status,
    );

Reservation reservation(String status) => Reservation(
      id: status,
      listingId: 'l1',
      listingTitle: 'Atomic Habits',
      sellerId: 's1',
      sellerName: 'Seller',
      buyerId: 'b1',
      buyerName: 'Buyer',
      status: status,
    );

void main() {
  group('Listing', () {
    test('shows whole prices without decimals', () {
      expect(listing(price: 300).priceText, 'EGP 300');
    });

    test('shows two decimals for fractional prices', () {
      expect(listing(price: 49.5).priceText, 'EGP 49.50');
    });

    test('only an available listing is available', () {
      expect(listing().isAvailable, isTrue);
      expect(listing(status: ListingStatus.reserved).isAvailable, isFalse);
      expect(listing(status: ListingStatus.sold).isAvailable, isFalse);
    });
  });

  group('Labels', () {
    test('listing statuses read well', () {
      expect(ListingStatus.label(ListingStatus.reservationPending), 'Reservation pending');
      expect(ListingStatus.label(ListingStatus.sold), 'Sold');
    });

    test('conditions read well', () {
      expect(ListingCondition.label('like_new'), 'Like new');
      expect(ListingCondition.values.length, 4);
    });

    test('reservation statuses read well', () {
      expect(ReservationStatus.label(ReservationStatus.accepted), 'Accepted');
      expect(ReservationStatus.label(ReservationStatus.cancelled), 'Cancelled');
    });
  });

  group('ReservationsFeed', () {
    test('counts only pending requests for my books', () {
      final feed = ReservationsFeed.ready(
        asBuyer: [reservation(ReservationStatus.pending)],
        asSeller: [
          reservation(ReservationStatus.pending),
          reservation(ReservationStatus.pending),
          reservation(ReservationStatus.accepted),
        ],
      );
      expect(feed.pendingForSeller, 2);
    });

    test('starts in the loading state', () {
      const feed = ReservationsFeed.loading();
      expect(feed.status, FeedStatus.loading);
      expect(feed.pendingForSeller, 0);
    });
  });
}
