import 'package:kizuna/features/safety.dart';
import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../anime/data/anime_repository.dart';
import '../../../anime/domain/models/anime.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../tracking/domain/models/tracking_entry.dart';
import '../../data/feed_repository.dart';

/// Bottom-sheet UI for creating a text post with an optional related anime.
///
/// The sheet returns `true` once the post has been queued (the optimistic
/// row is already inserted at the top of the feed by the controller). The
/// network call continues in the background; on failure a snackbar is
/// shown by the host and the temp row is rolled back automatically.
///
/// Image upload is intentionally out of scope.
/// Opens the post composer pre-tagged with [entry]'s anime.
Future<void> showComposeWithAnime(
  BuildContext context,
  WidgetRef ref,
  TrackingEntry entry,
) async {
  await showCreatePostSheet(context, prefilledAnime: entry.anime);
}

Future<bool?> showCreatePostSheet(
  BuildContext context, {
  AnimeSummary? prefilledAnime,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    useRootNavigator:
        true, // must use root nav so sheet shows above bottom nav bar
    builder: (_) => _CreatePostSheet(prefilledAnime: prefilledAnime),
  );
}

class _CreatePostSheet extends ConsumerStatefulWidget {
  const _CreatePostSheet({this.prefilledAnime});

  final AnimeSummary? prefilledAnime;

  @override
  ConsumerState<_CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends ConsumerState<_CreatePostSheet> {
  final _bodyController = TextEditingController();
  final _imageUrlController = TextEditingController();
  late AnimeSummary? _selectedAnime = widget.prefilledAnime;
  bool _submitting = false;
  String? _error;
  bool _showImageField = false;

  static const _maxBodyLength = 2000;

  @override
  void dispose() {
    _bodyController.dispose();
    _imageUrlController.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      !_submitting &&
      (_bodyController.text.trim().isNotEmpty ||
          _imageUrlController.text.trim().isNotEmpty);

  Future<void> _pickAnime() async {
    final picked = await showModalBottomSheet<AnimeSummary>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _AnimePickerSheet(),
    );
    if (picked != null && mounted) {
      setState(() => _selectedAnime = picked);
    }
  }

  Future<void> _submit() async {
    if (!await ensureTerms(context, ref) || !mounted) return;
    if (!_canSubmit) return;
    final author = ref.read(authControllerProvider).valueOrNull;
    if (author == null) {
      setState(() => _error = 'You must be signed in to post.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    // Capture before pop — once the sheet is gone the local context is
    // unmounted but the parent's messenger is still valid.
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final imageUrl = _imageUrlController.text.trim();
    final future = ref
        .read(homeFeedProvider.notifier)
        .createPost(
          author: author,
          body: _bodyController.text.trim(),
          relatedAnime: _selectedAnime,
          imageUrls: imageUrl.isNotEmpty ? [imageUrl] : [],
        );

    // Close immediately so the user sees the optimistic post at the top.
    navigator.pop(true);

    try {
      await future;
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Failed to post: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + viewInsets),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(
                'New post',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              FilledButton(
                onPressed: _canSubmit ? _submit : null,
                child: _submitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Post'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _bodyController,
            autofocus: true,
            maxLines: 6,
            minLines: 4,
            maxLength: _maxBodyLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: "What's on your mind?",
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Flexible(
                child: _AnimeTagRow(
                  anime: _selectedAnime,
                  onPick: _submitting ? null : _pickAnime,
                  onClear: _submitting
                      ? null
                      : () => setState(() => _selectedAnime = null),
                ),
              ),
              const Spacer(),
              IconButton(
                icon: Icon(
                  Icons.image_outlined,
                  color: _showImageField
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
                tooltip: 'Add image URL',
                onPressed: _submitting
                    ? null
                    : () => setState(() {
                        _showImageField = !_showImageField;
                        if (!_showImageField) {
                          _imageUrlController.clear();
                        }
                      }),
              ),
            ],
          ),
          if (_showImageField) ...[
            const SizedBox(height: 4),
            TextField(
              controller: _imageUrlController,
              decoration: const InputDecoration(
                hintText: 'Paste image URL…',
                prefixIcon: Icon(Icons.link),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              keyboardType: TextInputType.url,
              onChanged: (_) => setState(() {}),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
    );
  }
}

class _AnimeTagRow extends StatelessWidget {
  const _AnimeTagRow({
    required this.anime,
    required this.onPick,
    required this.onClear,
  });

  final AnimeSummary? anime;
  final VoidCallback? onPick;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    if (anime == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: onPick,
          icon: const Icon(Icons.movie_outlined),
          label: const Text('Tag anime'),
        ),
      );
    }
    return InputChip(
      avatar: anime!.coverImageUrl == null
          ? const Icon(Icons.movie_outlined, size: 18)
          : ClipOval(
              child: CachedNetworkImage(
                imageUrl: anime!.coverImageUrl!,
                width: 24,
                height: 24,
                fit: BoxFit.cover,
              ),
            ),
      label: Text(
        anime!.displayTitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onPressed: onPick,
      onDeleted: onClear,
    );
  }
}

class _AnimePickerSheet extends ConsumerStatefulWidget {
  const _AnimePickerSheet();

  @override
  ConsumerState<_AnimePickerSheet> createState() => _AnimePickerSheetState();
}

class _AnimePickerSheetState extends ConsumerState<_AnimePickerSheet> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  bool _loading = false;
  Object? _error;
  List<AnimeSummary> _results = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _runSearch(value);
    });
  }

  Future<void> _runSearch(String value) async {
    final q = value.trim();
    if (q.length < 2) {
      setState(() {
        _query = q;
        _results = const [];
        _error = null;
        _loading = false;
      });
      return;
    }
    setState(() {
      _query = q;
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref.read(animeRepositoryProvider).search(q);
      if (!mounted || _query != q) return;
      setState(() {
        _results = page.items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || _query != q) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                controller: _controller,
                autofocus: true,
                onChanged: _onChanged,
                decoration: const InputDecoration(
                  hintText: 'Search anime…',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(child: Text(_error.toString()));
    }
    if (_query.length < 2) {
      return const Center(child: Text('Type at least 2 characters to search.'));
    }
    if (_results.isEmpty) {
      return const Center(child: Text('No matches.'));
    }
    return ListView.separated(
      itemCount: _results.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final a = _results[i];
        return ListTile(
          leading: a.coverImageUrl == null
              ? const Icon(Icons.movie_outlined, size: 40)
              : ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: CachedNetworkImage(
                    imageUrl: a.coverImageUrl!,
                    width: 36,
                    height: 50,
                    fit: BoxFit.cover,
                  ),
                ),
          title: Text(
            a.displayTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            [
              if (a.format != null) a.format,
              if (a.seasonYear != null) '${a.seasonYear}',
            ].whereType<String>().join(' · '),
          ),
          onTap: () => Navigator.of(context).pop(a),
        );
      },
    );
  }
}
