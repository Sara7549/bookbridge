import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/books_provider.dart';
import 'providers/profile_provider.dart';
import 'routes.dart';
import 'services/auth_service.dart';
import 'services/books_service.dart';
import 'services/image_upload_service.dart';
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
          ),
        ),

        // Profile photo: pick, upload to Cloudinary, save the link.
        ChangeNotifierProvider<ProfileProvider>(
          create: (ctx) => ProfileProvider(
            ctx.read<ImageUploadService>(),
            ctx.read<UserService>(),
          ),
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
