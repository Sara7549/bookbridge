import 'package:flutter/material.dart';

import 'models/app_user.dart';
import 'models/book.dart';
import 'screens/alerts_screen.dart';
import 'screens/auth_gate.dart';
import 'screens/book_detail_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/create_listing_screen.dart';
import 'screens/edit_profile_screen.dart';
import 'screens/listing_detail_screen.dart';
import 'screens/scan_screen.dart';
import 'widgets/auth_guard.dart';

class AppRoutes {
  static const home = '/';
  static const editProfile = '/edit-profile';
  static const bookDetail = '/book';
  static const listingDetail = '/listing';
  static const createListing = '/create-listing';
  static const chat = '/chat';
  static const alerts = '/alerts';
  static const scanBook = '/scan-book';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case home:
        return MaterialPageRoute(settings: settings, builder: (_) => const AuthGate());

      // Protected routes that receive a parameter through `arguments`.
      case editProfile:
        final user = settings.arguments as AppUser;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => AuthGuard(child: EditProfileScreen(user: user)),
        );

      case bookDetail:
        final book = settings.arguments as Book;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => AuthGuard(child: BookDetailScreen(book: book)),
        );

      case listingDetail:
        final id = settings.arguments as String;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => AuthGuard(child: ListingDetailScreen(listingId: id)),
        );

      case scanBook:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const AuthGuard(child: ScanScreen()),
        );

      case alerts:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const AuthGuard(child: AlertsScreen()),
        );

      case chat:
        final reservationId = settings.arguments as String;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => AuthGuard(child: ChatScreen(reservationId: reservationId)),
        );

      case createListing:
        final seller = settings.arguments as AppUser;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => AuthGuard(child: CreateListingScreen(seller: seller)),
        );
    }
    return MaterialPageRoute(
      settings: settings,
      builder: (_) => const Scaffold(body: Center(child: Text('Page not found'))),
    );
  }
}
