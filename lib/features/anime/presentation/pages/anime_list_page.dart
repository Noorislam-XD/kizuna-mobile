import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../tracking/data/tracking_repository.dart';
import '../../../tracking/domain/models/tracking_entry.dart';

// ─── Sort options ────────────────────────────────────────────────────────────

enum _SortOption {
  titleAZ('A → Z', Icons.sort_by_alpha),
  titleZA('Z → A', Icons.sort_by_alpha),
  scoreHigh('Highest score', Icons.star),
  scoreLow('Lowest score', Icons.star_border),
  progressHigh('Most progress', Icons.bar_chart),
  recentlyAdded('Recently added', Icons.access_time);

  const _SortOption(this.label, this.icon);
  final String label;
  final IconData icon;
}

// ─── Page ────────────────────────────────────────────────────────────────────

class AnimeListPage extends ConsumerStatefulWidget {
  const AnimeListPage({super.key, required this.status});
  final TrackingStatus status;

  @override
  ConsumerState<AnimeListPage> createState() => _AnimeListPageState();
}

class _AnimeListPageState extends ConsumerState<AnimeListPage> {
  _SortOption _sort = _SortOption.recentlyAdded;
  String _filterText = '';

  List<TrackingEntry> _apply(List<TrackingEntry> raw) {
    final list = raw.where((e) {
      if (_filterText.isEmpty) return true;
      final title = (e.anime?.displayTitle ?? '').toLowerCase();
      return title.contains(_filterText.toLowerCase());
    }).toList();

    switch (_sort) {
      case _SortOption.titleAZ:
        list.sort((a, b) =>
            (a.anime?.displayTitle ?? '').compareTo(b.anime?.displayTitle ?? ''));
      case _SortOption.titleZA:
        list.sort((a, b) =>
            (b.anime?.displayTitle ?? '').compareTo(a.anime?.displayTitle ?? ''));
      case _SortOption.scoreHigh:
        list.sort((a, b) => (b.score ?? 0).compareTo(a.score ?? 0));
      case _SortOption.scoreLow:
        list.sort((a, b) => (a.score ?? 0).compareTo(b.score ?? 0));
      case _SortOption.progressHigh:
        list.sort((a, b) => b.progress.compareTo(a.progress));
      case _SortOption.recentlyAdded:
        list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    }
    return list;
  }

  Future<void> _showSortSheet() async {
    final picked = await showModalBottomSheet<_SortOption>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('Sort by',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            const Divider(height: 1),
            ..._SortOption.values.map((o) => ListTile(
                  leading: Icon(o.icon,
                      color: _sort == o
                          ? Theme.of(context).colorScheme.primary
                          : null),
                  title: Text(o.label),
                  trailing: _sort == o
                      ? Icon(Icons.check,
                          color: Theme.of(context).colorScheme.primary)
                      : null,
                  onTap: () => Navigator.pop(context, o),
                )),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _sort = picked);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final async = ref.watch(trackingListProvider(widget.status));
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.status.label),
        actions: [
          IconButton(
            icon: const Icon(Icons.sort),
            tooltip: 'Sort',
            onPressed: _showSortSheet,
          ),
        ],
      ),
      body: Column(
        children: [
          // Search/filter bar
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Filter by title…',
                isDense: true,
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _filterText.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () =>
                            setState(() => _filterText = ''),
                      )
                    : null,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (v) => setState(() => _filterText = v),
            ),
          ),

          // Sort chip row
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
            child: Row(
              children: [
                Icon(Icons.sort, size: 14,
                    color: cs.onSurfaceVariant),
                const SizedBox(width: 4),
                Text(_sort.label,
                    style: TextStyle(
                        fontSize: 12, color: cs.onSurfaceVariant)),
                const Spacer(),
                async.maybeWhen(
                  data: (e) {
                    final count = _apply(e).length;
                    return Text('$count anime',
                        style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant));
                  },
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
          ),

          // Grid
          Expanded(
            child: async.when(
              data: (entries) {
                final filtered = _apply(entries);
                if (filtered.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.movie_outlined,
                            size: 48, color: cs.outlineVariant),
                        const SizedBox(height: 12),
                        Text(
                          _filterText.isNotEmpty
                              ? 'No matches for "$_filterText"'
                              : 'No ${widget.status.label.toLowerCase()} anime.',
                          style: TextStyle(
                              color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  );
                }
                return GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 0.58,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final e = filtered[i];
                    final cover = e.coverImageUrl;
                    return GestureDetector(
                      onTap: () =>
                          context.push('/anime/${e.anilistId}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  cover == null
                                      ? ColoredBox(
                                          color:
                                              cs.surfaceContainerHigh,
                                          child: const Center(
                                              child: Icon(
                                                  Icons.movie_outlined,
                                                  size: 32)),
                                        )
                                      : CachedNetworkImage(
                                          imageUrl: cover,
                                          fit: BoxFit.cover,
                                        ),
                                  // Score badge
                                  if (e.score != null)
                                    Positioned(
                                      bottom: 4,
                                      right: 4,
                                      child: Container(
                                        padding:
                                            const EdgeInsets.symmetric(
                                                horizontal: 5,
                                                vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.7),
                                          borderRadius:
                                              BorderRadius.circular(5),
                                        ),
                                        child: Row(
                                          mainAxisSize:
                                              MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.star,
                                                size: 9,
                                                color: Color(
                                                    0xFFFFD700)),
                                            const SizedBox(width: 2),
                                            Text(
                                              e.score!
                                                  .toStringAsFixed(1),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 9,
                                                fontWeight:
                                                    FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            e.displayTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11, height: 1.2),
                          ),
                          if (e.totalProgress != null)
                            Text(
                              '${e.progressLabel} ${e.progress}/${e.totalProgress}',
                              style: TextStyle(
                                  fontSize: 10,
                                  color: cs.onSurfaceVariant),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
              error: (e, _) =>
                  Center(child: Text(e.toString())),
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
            ),
          ),
        ],
      ),
    );
  }
}
