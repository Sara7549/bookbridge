import 'package:flutter/material.dart';

import 'models/app_user.dart';
import 'screens/auth_gate.dart';
import 'screens/edit_profile_screen.dart';
import 'widgets/auth_guard.dart';

class AppRoutes {
  static const home = '/';
  static const editProfile = '/edit-profile';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case home:
        return MaterialPageRoute(settings: settings, builder: (_) => const AuthGate());

      // Protected route that receives a parameter through `arguments`.
      case editProfile:
        final user = settings.arguments as AppUser;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => AuthGuard(child: EditProfileScreen(user: user)),
        );
    }
    return MaterialPageRoute(
      settings: settings,
      builder: (_) => const Scaffold(body: Center(child: Text('Page not found'))),
    );
  }
}
