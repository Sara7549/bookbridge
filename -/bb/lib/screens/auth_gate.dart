import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../services/user_service.dart';
import 'home_shell.dart';
import 'login_screen.dart';

/// Chooses the first screen from the auth state (route guard for the app).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<User?>();
    if (user == null) return const LoginScreen();

    // Live profile document for the signed-in user. The key makes sure the
    // stream is recreated if a different account signs in.
    return StreamProvider<AppUser?>(
      key: ValueKey(user.uid),
      create: (ctx) => ctx.read<UserService>().watchUser(user.uid),
      initialData: null,
      child: const HomeShell(),
    );
  }
}
