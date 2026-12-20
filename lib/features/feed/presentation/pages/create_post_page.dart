import 'package:kizuna/features/safety.dart';
import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../anime/data/anime_repository.dart';
import '../../../anime/domain/models/anime.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/feed_repository.dart';

class CreatePostPage extends ConsumerStatefulWidget {
  const CreatePostPage({super.key, this.prefilledAnimeId, this.prefilledAnime});

  /// Optional AniList ID to pre-tag an anime (passed from anime detail page).
  final int? prefilledAnimeId;

  /// Optional AnimeSummary object passed via router extra.
  final AnimeSummary? prefilledAnime;

  @override
  ConsumerState<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends ConsumerState<CreatePostPage> {
  final _bodyCtrl = TextEditingController();
  AnimeSummary? _selectedAnime;
  bool _submitting = false;
  String? _error;
  final List<XFile> _images = [];
  final _picker = ImagePicker();

  static const _maxLen = 2000;
  static const _maxImages = 4;

  @override
  void initState() {
    super.initState();
    _bodyCtrl.addListener(() => setState(() {}));
    if (widget.prefilledAnime != null) {
      _selectedAnime = widget.prefilledAnime;
    } else if (widget.prefilledAnimeId != null) {
      _loadPrefilledAnime(widget.prefilledAnimeId!);
    }
  }

  Future<void> _loadPrefilledAnime(int id) async {
    try {
      final anime = await ref.read(animeRepositoryProvider).detail(id);
      if (mounted) setState(() => _selectedAnime = anime);
    } catch (_) {}
  }

  @override
  void dispose() {
    _bodyCtrl.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      !_submitting && (_bodyCtrl.text.trim().isNotEmpty || _images.isNotEmpty);

  Future<void> _pickImages(ImageSource source) async {
    try {
      if (source == ImageSource.gallery) {
        final picked = await _picker.pickMultiImage(
          imageQuality: 80,
          maxWidth: 1920,
          maxHeight: 1080,
        );
        if (picked.isEmpty || !mounted) return;
        final remaining = _maxImages - _images.length;
        setState(() => _images.addAll(picked.take(remaining)));
      } else {
        final picked = await _picker.pickImage(
          source: source,
          imageQuality: 80,
          maxWidth: 1920,
          maxHeight: 1080,
        );
        if (picked == null || !mounted) return;
        if (_images.length < _maxImages) {
          setState(() => _images.add(picked));
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not pick image: $e');
    }
  }

  void _removeImage(int idx) => setState(() => _images.removeAt(idx));

  Future<void> _pickAnime() async {
    final picked = await showModalBottomSheet<AnimeSummary>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _AnimePickerSheet(),
    );
    if (picked != null && mounted) setState(() => _selectedAnime = picked);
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

    // Try uploading images to backend; fall back to empty list on failure.
    List<String> imageUrls = [];
    if (_images.isNotEmpty) {
      try {
        imageUrls = await ref
            .read(feedRepositoryProvider)
            .uploadImages(_images.map((f) => File(f.path)).toList());
      } catch (_) {
        // Upload not supported — post without images or show error
        if (mounted) {
          setState(() {
            _error = 'Image upload failed. Post will be text-only.';
            _submitting = false;
          });
        }
        return;
      }
    }

    try {
      await ref
          .read(homeFeedProvider.notifier)
          .createPost(
            author: author,
            body: _bodyCtrl.text.trim(),
            relatedAnime: _selectedAnime,
            imageUrls: imageUrls,
          );
      if (mounted) context.pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = 'Failed to post: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('New Post'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Text body ──
                  TextField(
                    controller: _bodyCtrl,
                    autofocus: widget.prefilledAnimeId == null,
                    maxLines: 8,
                    minLines: 4,
                    maxLength: _maxLen,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText:
                          "What's on your mind? Share your anime thoughts…",
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ── Image previews ──
                  if (_images.isNotEmpty) ...[
                    SizedBox(
                      height: 100,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _images.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) => Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.file(
                                File(_images[i].path),
                                width: 100,
                                height: 100,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: GestureDetector(
                                onTap: () => _removeImage(i),
                                child: Container(
                                  decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle,
                                  ),
                                  padding: const EdgeInsets.all(3),
                                  child: const Icon(
                                    Icons.close,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // ── Toolbar row ──
                  Row(
                    children: [
                      // Anime tag
                      Expanded(
                        child: _selectedAnime == null
                            ? TextButton.icon(
                                onPressed: _submitting ? null : _pickAnime,
                                icon: const Icon(Icons.movie_outlined),
                                label: const Text('Tag anime'),
                              )
                            : InputChip(
                                avatar: _selectedAnime!.coverImageUrl == null
                                    ? const Icon(Icons.movie_outlined, size: 18)
                                    : ClipOval(
                                        child: CachedNetworkImage(
                                          imageUrl:
                                              _selectedAnime!.coverImageUrl!,
                                          width: 24,
                                          height: 24,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                label: Text(
                                  _selectedAnime!.displayTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onPressed: _submitting ? null : _pickAnime,
                                onDeleted: _submitting
                                    ? null
                                    : () =>
                                          setState(() => _selectedAnime = null),
                              ),
                      ),

                      // Gallery picker
                      if (_images.length < _maxImages)
                        IconButton(
                          icon: Icon(
                            Icons.photo_library_outlined,
                            color: _images.isNotEmpty ? cs.primary : null,
                          ),
                          tooltip: 'Add from gallery',
                          onPressed: _submitting
                              ? null
                              : () => _pickImages(ImageSource.gallery),
                        ),

                      // Camera picker
                      if (_images.length < _maxImages)
                        IconButton(
                          icon: const Icon(Icons.camera_alt_outlined),
                          tooltip: 'Take photo',
                          onPressed: _submitting
                              ? null
                              : () => _pickImages(ImageSource.camera),
                        ),
                    ],
                  ),

                  // ── Error ──
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: cs.error)),
                  ],
                ],
              ),
            ),
          ),

          // ── Sticky Post button ──
          Container(
            decoration: BoxDecoration(
              color: cs.surface,
              border: Border(
                top: BorderSide(
                  color: cs.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
            ),
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              10 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: SafeArea(
              top: false,
              child: FilledButton(
                onPressed: _canSubmit ? _submit : null,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Post'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Anime picker sheet
// ---------------------------------------------------------------------------

class _AnimePickerSheet extends ConsumerStatefulWidget {
  const _AnimePickerSheet();

  @override
  ConsumerState<_AnimePickerSheet> createState() => _AnimePickerSheetState();
}

class _AnimePickerSheetState extends ConsumerState<_AnimePickerSheet> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  String _query = '';
  bool _loading = false;
  Object? _error;
  List<AnimeSummary> _results = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String val) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _runSearch(val));
  }

  Future<void> _runSearch(String val) async {
    final q = val.trim();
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
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.7,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _ctrl,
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
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error.toString()));
    if (_query.length < 2) {
      return const Center(child: Text('Type at least 2 characters to search.'));
    }
    if (_results.isEmpty) return const Center(child: Text('No matches.'));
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
