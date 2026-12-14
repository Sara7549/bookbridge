import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'navigation_keys.dart';
import 'providers/alert_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/books_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/listing_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/recommendation_provider.dart';
import 'providers/reservation_provider.dart';
import 'routes.dart';
import 'services/alert_service.dart';
import 'services/auth_service.dart';
import 'services/books_service.dart';
import 'services/chat_service.dart';
import 'services/cover_text_service.dart';
import 'services/gemini_service.dart';
import 'services/image_upload_service.dart';
import 'services/listing_service.dart';
import 'services/notification_service.dart';
import 'services/reservation_service.dart';
import 'services/user_service.dart';

class BookBridgeApp extends StatelessWidget {
  const BookBridgeApp({super.key});

  static const _seed = Color(0xFF1F6F5C);

  ThemeData _theme(Brightness brightness) => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _seed,
          brightness: brightness,
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Plain services (no state, just wrappers around Firebase / REST).
        Provider<AuthService>(create: (_) => AuthService()),
        Provider<UserService>(create: (_) => UserService()),
        Provider<BooksService>(create: (_) => BooksService()),
        Provider<ImageUploadService>(create: (_) => ImageUploadService()),
        Provider<ListingService>(create: (_) => ListingService()),
        Provider<ReservationService>(create: (_) => ReservationService()),
        Provider<ChatService>(create: (_) => ChatService()),
        Provider<NotificationService>(create: (_) => NotificationService()),
        Provider<AlertService>(create: (_) => AlertService()),
        Provider<GeminiService>(create: (_) => GeminiService()),
        Provider<CoverTextService>(
          create: (_) => CoverTextService(),
          dispose: (_, service) => service.dispose(),
        ),

        // Live stream: the signed-in user (null when signed out).
        // initialData avoids a flash of the login screen on app start.
        StreamProvider<User?>(
          create: (_) => FirebaseAuth.instance.authStateChanges(),
          initialData: FirebaseAuth.instance.currentUser,
        ),

        // UI state for sign in / sign up / profile edits.
        ChangeNotifierProvider<AppAuthProvider>(
          create: (ctx) => AppAuthProvider(
            ctx.read<AuthService>(),
            ctx.read<UserService>(),
            ctx.read<NotificationService>(),
          ),
        ),

        // Profile photo: pick, upload to Cloudinary, save the link.
        ChangeNotifierProvider<ProfileProvider>(
          create: (ctx) => ProfileProvider(
            ctx.read<ImageUploadService>(),
            ctx.read<UserService>(),
          ),
        ),

        // Marketplace actions: publish, mark sold, delete.
        ChangeNotifierProvider<ListingProvider>(
          create: (ctx) => ListingProvider(
            ctx.read<ListingService>(),
            ctx.read<ImageUploadService>(),
          ),
        ),

        // Reservation actions: request, accept, reject, cancel.
        ChangeNotifierProvider<ReservationProvider>(
          create: (ctx) => ReservationProvider(ctx.read<ReservationService>()),
        ),

        // Chat: sending messages (the message list is a live stream in the chat screen).
        ChangeNotifierProvider<ChatProvider>(
          create: (ctx) => ChatProvider(ctx.read<ChatService>()),
        ),

        // Book alerts: "notify me when this book is listed".
        ChangeNotifierProvider<AlertProvider>(
          create: (ctx) => AlertProvider(ctx.read<AlertService>()),
        ),

        // Personalised suggestions. Like the book search state, this follows the
        // signed-in account (interests and suggestions are saved per account).
        ChangeNotifierProxyProvider<User?, RecommendationProvider>(
          create: (ctx) => RecommendationProvider(
            ctx.read<GeminiService>(),
            ctx.read<BooksService>(),
          ),
          update: (ctx, user, rec) => (rec ??
              RecommendationProvider(ctx.read<GeminiService>(), ctx.read<BooksService>()))
            ..setUser(user?.uid),
        ),

        // Book search state. It depends on the signed-in user, so each account
        // gets its own results and recent searches.
        ChangeNotifierProxyProvider<User?, BooksProvider>(
          create: (ctx) => BooksProvider(ctx.read<BooksService>()),
          update: (ctx, user, books) =>
              (books ?? BooksProvider(ctx.read<BooksService>()))..setUser(user?.uid),
        ),
      ],
      child: MaterialApp(
        title: 'BookBridge',
        navigatorKey: navigatorKey,
        scaffoldMessengerKey: messengerKey,
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        themeMode: ThemeMode.system,
        initialRoute: AppRoutes.home,
        onGenerateRoute: AppRoutes.onGenerateRoute,
      ),
    );
  }
}
