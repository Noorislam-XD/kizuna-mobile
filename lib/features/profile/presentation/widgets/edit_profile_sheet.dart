import 'dart:convert';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';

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
  String? _oldPhoto;
  Uint8List? _photo;
  bool _remove = false;
  bool _saving = false;
  bool _picking = false;
  String? _error;
  late final TextEditingController _bannerUrl;
  String? _oldBanner;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider).valueOrNull;
    _displayName = TextEditingController(text: user?.displayName ?? '');
    _bio = TextEditingController(text: user?.bio ?? '');
    _oldPhoto = user?.avatarUrl;
    _oldBanner = user?.bannerUrl;
    _bannerUrl = TextEditingController(text: user?.bannerUrl ?? '');
  }

  @override
  void dispose() {
    _displayName.dispose();
    _bio.dispose();
    _bannerUrl.dispose();
    super.dispose();
  }

  Future<void> _choosePhoto() async {
    if (_saving || _picking) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 768,
        maxHeight: 768,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      final size = await file.length();
      if (!mounted) return;
      if (size > 2 * 1024 * 1024) {
        setState(() => _error = 'Choose a photo smaller than 2 MB.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (mounted) {
        setState(() {
          _photo = bytes;
          _remove = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not open this photo. Choose a JPEG, PNG or WebP image.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _picking) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await ref
          .read(profileRepositoryProvider)
          .updateMe(
            displayName: _displayName.text.trim().isEmpty
                ? null
                : _displayName.text.trim(),
            bio: _bio.text.trim().isEmpty ? null : _bio.text.trim(),
            avatarData: _photo == null ? null : base64Encode(_photo!),
            removeAvatar: _remove,
            bannerUrl: _bannerUrl.text.trim() != (_oldBanner ?? '')
                ? _bannerUrl.text.trim()
                : null,
          );
      // Refresh the auth state so ProfilePage picks up the new values.
      await ref.read(authControllerProvider.notifier).refreshFromUser(updated);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    final cs = Theme.of(context).colorScheme;
    final ImageProvider? preview = _photo != null
        ? MemoryImage(_photo!)
        : _remove || (_oldPhoto ?? '').isEmpty
        ? null
        : CachedNetworkImageProvider(_oldPhoto!);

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
            Center(
              child: Semantics(
                button: true,
                label: 'Choose profile photo',
                child: InkWell(
                  onTap: _choosePhoto,
                  customBorder: const CircleBorder(),
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 46,
                        backgroundColor: cs.surfaceContainerHighest,
                        backgroundImage: preview,
                        child: _picking
                            ? const CircularProgressIndicator()
                            : preview == null
                            ? const Icon(Icons.person_outline, size: 42)
                            : null,
                      ),
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: cs.primary,
                        child: Icon(
                          Icons.camera_alt_outlined,
                          size: 18,
                          color: cs.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  onPressed: _saving || _picking ? null : _choosePhoto,
                  child: const Text('Choose photo'),
                ),
                if (preview != null)
                  TextButton(
                    onPressed: _saving || _picking
                        ? null
                        : () => setState(() {
                            _photo = null;
                            _remove = true;
                            _error = null;
                          }),
                    child: const Text('Remove'),
                  ),
              ],
            ),
            const Text(
              'Your photo is visible to anyone with the image link. Tap Save to apply changes.',
              textAlign: TextAlign.center,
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
            if (ref.watch(authControllerProvider).valueOrNull?.isPremium ==
                true)
              TextFormField(
                controller: _bannerUrl,
                decoration: const InputDecoration(labelText: 'Banner URL'),
                keyboardType: TextInputType.url,
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(_error!, style: TextStyle(color: cs.error)),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving || _picking ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
