import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';
import '../routes.dart';
import '../services/image_upload_service.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _changePhoto(BuildContext context, String uid) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !context.mounted) return;

    final profile = context.read<ProfileProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await profile.changePhoto(uid, source);

    if (ok) {
      messenger.showSnackBar(const SnackBar(content: Text('Profile photo updated')));
    } else if (profile.error != null) {
      messenger.showSnackBar(SnackBar(content: Text(profile.error!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final authUser = context.watch<User?>();
    final profile = context.watch<AppUser?>();
    final isUploading = context.watch<ProfileProvider>().isUploading;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: profile == null
          ? const Center(child: CircularProgressIndicator.adaptive())
          : ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Center(
                  child: GestureDetector(
                    onTap: isUploading ? null : () => _changePhoto(context, profile.uid),
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 48,
                          foregroundImage: (profile.photoUrl != null && !isUploading)
                              ? NetworkImage(ImageUploadService.thumbnail(profile.photoUrl!))
                              : null,
                          // Shown while uploading, or if there is no photo / it fails to load.
                          child: isUploading
                              ? const CircularProgressIndicator.adaptive()
                              : Text(
                                  profile.displayName.isEmpty
                                      ? '?'
                                      : profile.displayName[0].toUpperCase(),
                                  style: const TextStyle(fontSize: 36),
                                ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: scheme.primary,
                            child: Icon(Icons.camera_alt, size: 16, color: scheme.onPrimary),
                          ),
                        ),
                      ],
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
