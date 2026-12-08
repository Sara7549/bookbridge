import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../providers/auth_provider.dart';
import '../routes.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authUser = context.watch<User?>();
    final profile = context.watch<AppUser?>();

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: profile == null
          ? const Center(child: CircularProgressIndicator.adaptive())
          : ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Center(
                  child: CircleAvatar(
                    radius: 48,
                    // Profile photo upload comes once the storage backend is chosen.
                    child: Text(
                      profile.displayName.isEmpty
                          ? '?'
                          : profile.displayName[0].toUpperCase(),
                      style: const TextStyle(fontSize: 36),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  profile.displayName,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(authUser?.email ?? '', textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Center(
                  child: Chip(
                    label: Text(profile.isModerator ? 'Moderator' : 'Reader'),
                  ),
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  icon: const Icon(Icons.edit),
                  label: const Text('Edit profile'),
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.editProfile,
                    arguments: profile,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.logout),
                  label: const Text('Log out'),
                  onPressed: () => context.read<AppAuthProvider>().signOut(),
                ),
              ],
            ),
    );
  }
}

