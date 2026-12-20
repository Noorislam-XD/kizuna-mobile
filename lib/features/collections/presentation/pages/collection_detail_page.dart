import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../anime/data/anime_repository.dart';
import '../../../anime/domain/models/anime.dart';
import '../../../manga/data/manga_repository.dart';
import '../../../manga/domain/models/manga.dart';
import '../../data/collection_repository.dart';
import '../../domain/models/collection.dart';
import '../widgets/edit_collection_sheet.dart';

final _collectionDetailProvider =
    FutureProvider.autoDispose.family<Collection, String>((ref, id) {
  return ref.read(collectionRepositoryProvider).get(id);
});

class CollectionDetailPage extends ConsumerWidget {
  const CollectionDetailPage({super.key, required this.collectionId});

  final String collectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_collectionDetailProvider(collectionId));
    return async.when(
      data: (c) => _DetailView(collection: c),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(e.toString())),
      ),
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _DetailView extends ConsumerWidget {
  const _DetailView({required this.collection});

  final Collection collection;

  Future<void> _addMedia(
      BuildContext context, WidgetRef ref, String collectionId) async {
    final isManga = collection.mediaType == 'manga';
    final picked = isManga
        // ignore: use_build_context_synchronously
        ? await _showMangaPicker(context, ref)
        // ignore: use_build_context_synchronously
        : await _showAnimePicker(context, ref);
    if (picked == null || !context.mounted) return;

    final noteCtrl = TextEditingController();
    final title = picked is MangaSummary
        ? picked.displayTitle
        : (picked as AnimeSummary).displayTitle;
    final anilistId = picked is MangaSummary
        ? picked.anilistId
        : (picked as AnimeSummary).anilistId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        content: TextField(
          controller: noteCtrl,
          autofocus: false,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Add a note (optional)',
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(collectionRepositoryProvider).addItem(
            collectionId,
            anilistId,
            mediaType: collection.mediaType,
            note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
          );
      ref.invalidate(_collectionDetailProvider(collectionId));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = collection.items;
    return Scaffold(
      appBar: AppBar(
        title: Text(collection.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip:
                collection.mediaType == 'manga' ? 'Add manga' : 'Add anime',
            onPressed: () => _addMedia(context, ref, collection.id),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') {
                final updated =
                    await showEditCollectionSheet(context, collection);
                if (updated != null) {
                  ref.invalidate(_collectionDetailProvider(collection.id));
                }
              } else if (v == 'delete') {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Delete collection?'),
                    content: const Text('This cannot be undone.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          child: const Text('Delete')),
                    ],
                  ),
                );
                if (confirmed == true && context.mounted) {
                  await ref
                      .read(collectionRepositoryProvider)
                      .delete(collection.id);
                  if (context.mounted) Navigator.of(context).pop();
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async =>
            ref.refresh(_collectionDetailProvider(collection.id).future),
        child: items.isEmpty
            ? Center(
                child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (collection.description != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                      child: Text(collection.description!,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium),
                    ),
                  Text(
                    collection.mediaType == 'manga'
                        ? 'No manga yet. Tap + to add some.'
                        : 'No anime yet. Tap + to add some.',
                  ),
                ],
              ))
            : ListView.separated(
                itemCount:
                    items.length + (collection.description != null ? 1 : 0),
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  if (collection.description != null && i == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Text(
                        collection.description!,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    );
                  }
                  final idx = i - (collection.description != null ? 1 : 0);
                  final item = items[idx];
                  final isManga = item.mediaType == 'manga';
                  final cover = isManga
                      ? item.manga?.coverImageUrl
                      : item.anime?.coverImageUrl;
                  final title = isManga
                      ? item.manga?.displayTitle ?? 'Manga #${item.anilistId}'
                      : item.anime?.displayTitle ?? 'Anime #${item.anilistId}';
                  return ListTile(
                    leading: cover == null
                        ? Icon(isManga
                            ? Icons.menu_book_outlined
                            : Icons.movie_outlined)
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: CachedNetworkImage(
                              imageUrl: cover,
                              width: 44,
                              height: 60,
                              fit: BoxFit.cover,
                            ),
                          ),
                    title: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: item.note != null ? Text(item.note!) : null,
                    onTap: () => context.push(
                      isManga
                          ? '/manga/${item.anilistId}'
                          : '/anime/${item.anilistId}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      tooltip: 'Remove',
                      onPressed: () async {
                        await ref
                            .read(collectionRepositoryProvider)
                            .removeItem(collection.id, item.id);
                        ref.invalidate(
                            _collectionDetailProvider(collection.id));
                      },
                    ),
                  );
                },
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Anime picker (reusable search bottom sheet)
// ---------------------------------------------------------------------------

Future<AnimeSummary?> _showAnimePicker(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<AnimeSummary>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _AnimePicker(ref: ref),
  );
}

class _AnimePicker extends StatefulWidget {
  const _AnimePicker({required this.ref});

  final WidgetRef ref;

  @override
  State<_AnimePicker> createState() => _AnimePickerState();
}

class _AnimePickerState extends State<_AnimePicker> {
  final _controller = TextEditingController();
  List<AnimeSummary> _results = const [];
  bool _loading = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    if (q.trim().length < 2) {
      setState(() => _results = const []);
      return;
    }
    setState(() => _loading = true);
    try {
      final page =
          await widget.ref.read(animeRepositoryProvider).search(q.trim());
      if (mounted) setState(() => _results = page.items);
    } finally {
      if (mounted) setState(() => _loading = false);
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
                onChanged: _search,
                decoration: const InputDecoration(
                  hintText: 'Search anime to add...',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _results.isEmpty
                      ? const Center(child: Text('Type to search anime.'))
                      : ListView.separated(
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
                              title: Text(a.displayTitle,
                                  maxLines: 2, overflow: TextOverflow.ellipsis),
                              subtitle: Text([
                                if (a.format != null) a.format,
                                if (a.seasonYear != null) '${a.seasonYear}',
                              ].whereType<String>().join(' - ')),
                              onTap: () => Navigator.of(context).pop(a),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<MangaSummary?> _showMangaPicker(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<MangaSummary>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _MangaPicker(ref: ref),
  );
}

class _MangaPicker extends StatefulWidget {
  const _MangaPicker({required this.ref});

  final WidgetRef ref;

  @override
  State<_MangaPicker> createState() => _MangaPickerState();
}

class _MangaPickerState extends State<_MangaPicker> {
  final _controller = TextEditingController();
  List<MangaSummary> _results = const [];
  bool _loading = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    if (q.trim().length < 2) {
      setState(() => _results = const []);
      return;
    }
    setState(() => _loading = true);
    try {
      final page =
          await widget.ref.read(mangaRepositoryProvider).search(q.trim());
      if (mounted) setState(() => _results = page.items);
    } finally {
      if (mounted) setState(() => _loading = false);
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
                onChanged: _search,
                decoration: const InputDecoration(
                  hintText: 'Search manga to add...',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _results.isEmpty
                      ? const Center(child: Text('Type to search manga.'))
                      : ListView.separated(
                          itemCount: _results.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final manga = _results[i];
                            return ListTile(
                              leading: manga.coverImageUrl == null
                                  ? const Icon(Icons.menu_book_outlined,
                                      size: 40)
                                  : ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: CachedNetworkImage(
                                        imageUrl: manga.coverImageUrl!,
                                        width: 36,
                                        height: 50,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                              title: Text(
                                manga.displayTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text([
                                if (manga.format != null) manga.format,
                                if (manga.startYear != null)
                                  '${manga.startYear}',
                              ].whereType<String>().join(' - ')),
                              onTap: () => Navigator.of(context).pop(manga),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
