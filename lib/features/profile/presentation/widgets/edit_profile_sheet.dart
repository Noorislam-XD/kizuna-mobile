import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../feed/data/feed_repository.dart';
import '../../data/profile_repository.dart';

/// Opens a modal bottom sheet for editing the current user's profile.
Future<void> showEditProfileSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _EditProfileSheet(),
  );
}

class _EditProfileSheet extends ConsumerStatefulWidget {
  const _EditProfileSheet();

  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  late final TextEditingController _displayName;
  late final TextEditingController _bio;
  late final TextEditingController _avatarUrl;
  late final TextEditingController _bannerUrl;
  bool _saving = false;
  bool _uploadingAvatar = false;
  bool _uploadingBanner = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider).valueOrNull;
    _displayName = TextEditingController(text: user?.displayName ?? '');
    _bio = TextEditingController(text: user?.bio ?? '');
    _avatarUrl = TextEditingController(text: user?.avatarUrl ?? '');
    _bannerUrl = TextEditingController(text: user?.bannerUrl ?? '');
  }

  @override
  void dispose() {
    _displayName.dispose();
    _bio.dispose();
    _avatarUrl.dispose();
    _bannerUrl.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadAvatar() async {
    if (_uploadingAvatar) return;
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;

    setState(() => _uploadingAvatar = true);
    try {
      final urls = await ref
          .read(feedRepositoryProvider)
          .uploadImages([File(picked.path)]);
      if (urls.isNotEmpty && mounted) {
        setState(() => _avatarUrl.text = urls.first);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Avatar upload failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _pickAndUploadBanner() async {
    if (_uploadingBanner) return;
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1920,
      maxHeight: 1080,
      imageQuality: 85,
    );
    if (picked == null) return;

    setState(() => _uploadingBanner = true);
    try {
      final urls = await ref
          .read(feedRepositoryProvider)
          .uploadImages([File(picked.path)]);
      if (urls.isNotEmpty && mounted) {
        setState(() => _bannerUrl.text = urls.first);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Banner upload failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingBanner = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final updated = await ref.read(profileRepositoryProvider).updateMe(
            displayName: _displayName.text.trim().isEmpty
                ? null
                : _displayName.text.trim(),
            bio: _bio.text.trim().isEmpty ? null : _bio.text.trim(),
            avatarUrl: _avatarUrl.text.trim().isEmpty
                ? null
                : _avatarUrl.text.trim(),
            bannerUrl: _bannerUrl.text.trim().isEmpty
                ? null
                : _bannerUrl.text.trim(),
          );
      // Refresh the auth state so ProfilePage picks up the new values.
      await ref
          .read(authControllerProvider.notifier)
          .refreshFromUser(updated);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    final cs = Theme.of(context).colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + viewInsets),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Edit Profile',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            // Avatar picker header
            Center(
              child: Stack(
                children: [
                  GestureDetector(
                    onTap: _pickAndUploadAvatar,
                    child: CircleAvatar(
                      radius: 44,
                      backgroundColor: cs.surfaceContainerHighest,
                      backgroundImage: _avatarUrl.text.trim().isNotEmpty
                          ? CachedNetworkImageProvider(_avatarUrl.text.trim())
                          : null,
                      child: _uploadingAvatar
                          ? const CircularProgressIndicator(strokeWidth: 2)
                          : (_avatarUrl.text.trim().isEmpty
                              ? Icon(Icons.person, size: 44, color: cs.onSurfaceVariant)
                              : null),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: _pickAndUploadAvatar,
                      child: CircleAvatar(
                        radius: 15,
                        backgroundColor: cs.primary,
                        child: Icon(
                          Icons.camera_alt,
                          size: 16,
                          color: cs.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _displayName,
              decoration: const InputDecoration(
                labelText: 'Display name',
                isDense: true,
              ),
              maxLength: 64,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _bio,
              decoration: const InputDecoration(
                labelText: 'Bio',
                isDense: true,
              ),
              maxLines: 4,
              minLines: 2,
              maxLength: 2000,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _avatarUrl,
              decoration: InputDecoration(
                labelText: 'Avatar URL',
                isDense: true,
                suffixIcon: _uploadingAvatar
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : IconButton(
                        icon: const Icon(Icons.photo_library_outlined),
                        tooltip: 'Upload avatar from gallery',
                        onPressed: _pickAndUploadAvatar,
                      ),
              ),
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _bannerUrl,
              decoration: InputDecoration(
                labelText: 'Banner URL',
                isDense: true,
                suffixIcon: _uploadingBanner
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : IconButton(
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        tooltip: 'Upload banner from gallery',
                        onPressed: _pickAndUploadBanner,
                      ),
              ),
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
