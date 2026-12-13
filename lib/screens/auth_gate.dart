import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/listing.dart';
import '../models/reservation.dart';
import '../services/listing_service.dart';
import '../services/reservation_service.dart';
import '../services/user_service.dart';
import '../widgets/notification_binder.dart';
import 'home_shell.dart';
import 'login_screen.dart';

/// Chooses the first screen from the auth state (route guard for the app).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<User?>();
    if (user == null) return const LoginScreen();

    // Live data for the signed-in user. The key recreates the streams if a
    // different account signs in.
    return MultiProvider(
      key: ValueKey(user.uid),
      providers: [
        StreamProvider<AppUser?>(
          create: (ctx) => ctx.read<UserService>().watchUser(user.uid),
          initialData: null,
        ),
        StreamProvider<ListingsFeed>(
          create: (ctx) => ctx.read<ListingService>().watchFeed(),
          initialData: const ListingsFeed.loading(),
          catchError: (_, __) => const ListingsFeed.error(),
        ),
        StreamProvider<ReservationsFeed>(
          create: (ctx) => ctx.read<ReservationService>().watchMine(user.uid),
          initialData: const ReservationsFeed.loading(),
          catchError: (_, __) => const ReservationsFeed.error(),
        ),
      ],
      child: NotificationBinder(uid: user.uid, child: const HomeShell()),
    );
  }
}
