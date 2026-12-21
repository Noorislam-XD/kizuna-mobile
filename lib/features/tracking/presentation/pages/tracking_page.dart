import 'dart:async';
import 'import_page.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../data/tracking_repository.dart';
import '../../domain/models/tracking_entry.dart';
import '../widgets/edit_tracking_sheet.dart';
import '../widgets/tracking_progress_bar.dart';

class TrackingPage extends ConsumerStatefulWidget {
  const TrackingPage({super.key});

  @override
  ConsumerState<TrackingPage> createState() => _TrackingPageState();
}

class _TrackingPageState extends ConsumerState<TrackingPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;
  final _searchController = TextEditingController();
  String _filter = '';
  Timer? _debounce;
  bool _showSearch = false;
  String _mediaType = 'anime';
  bool _gridView = false;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: TrackingStatus.values.length, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _filter = value.toLowerCase());
    });
  }

  void _toggleSearch() {
    setState(() {
      _showSearch = !_showSearch;
      if (!_showSearch) {
        _searchController.clear();
        _filter = '';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _showSearch
            ? TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: _onSearch,
                decoration: const InputDecoration(
                  hintText: 'Filter by title...',
                  border: InputBorder.none,
                ),
              )
            : const Text('Library'),
        actions: [
          if (!_showSearch)
            IconButton(
              icon: const Icon(Icons.file_upload_outlined),
              tooltip: 'Import anime',
              onPressed: () => Navigator.of(
                context,
                rootNavigator: true,
              ).push(MaterialPageRoute(builder: (_) => const ImportPage())),
            ),
          IconButton(
            onPressed: () => context.go('/collections'),
            icon: const Icon(Icons.collections_bookmark_outlined),
            tooltip: 'Collections',
          ),
          IconButton(
            icon: Icon(_showSearch ? Icons.close : Icons.search),
            tooltip: _showSearch ? 'Close search' : 'Filter',
            onPressed: _toggleSearch,
          ),
          IconButton(
            icon: Icon(_gridView ? Icons.view_list : Icons.grid_view),
            tooltip: _gridView ? 'List view' : 'Grid view',
            onPressed: () => setState(() => _gridView = !_gridView),
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          isScrollable: true,
          tabs: [for (final s in TrackingStatus.values) Tab(text: s.label)],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'anime',
                  label: Text('Anime'),
                  icon: Icon(Icons.movie_outlined),
                ),
                ButtonSegment(
                  value: 'manga',
                  label: Text('Manga'),
                  icon: Icon(Icons.menu_book_outlined),
                ),
              ],
              selected: {_mediaType},
              onSelectionChanged: (values) {
                setState(() => _mediaType = values.first);
              },
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tab,
              children: [
                for (final s in TrackingStatus.values)
                  _StatusList(
                    status: s,
                    filter: _filter,
                    mediaType: _mediaType,
                    gridView: _gridView,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _dateRange(TrackingEntry e) {
  final fmt = DateFormat.yMMMd();
  if (e.startedAt != null && e.finishedAt != null) {
    return '${fmt.format(e.startedAt!.toLocal())} - ${fmt.format(e.finishedAt!.toLocal())}';
  }
  if (e.startedAt != null) {
    return 'Started ${fmt.format(e.startedAt!.toLocal())}';
  }
  return 'Finished ${fmt.format(e.finishedAt!.toLocal())}';
}

class _StatusList extends ConsumerWidget {
  const _StatusList({
    required this.status,
    required this.filter,
    required this.mediaType,
    required this.gridView,
  });

  final TrackingStatus status;
  final String filter;
  final String mediaType;
  final bool gridView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (status: status, mediaType: mediaType);
    final async = ref.watch(mediaTrackingListProvider(key));
    return RefreshIndicator(
      onRefresh: () async => ref.refresh(mediaTrackingListProvider(key).future),
      child: async.when(
        data: (entries) {
          final visible = filter.isEmpty
              ? entries
              : entries
                    .where((e) => e.displayTitle.toLowerCase().contains(filter))
                    .toList();
          if (entries.isEmpty) {
            return const Center(child: Text('Nothing here yet.'));
          }
          if (visible.isEmpty) {
            return const Center(child: Text('No matches.'));
          }
          if (gridView) {
            return GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 0.54,
                crossAxisSpacing: 10,
                mainAxisSpacing: 12,
              ),
              itemCount: visible.length,
              itemBuilder: (_, i) => _TrackingGridTile(
                entry: visible[i],
                onChanged: () {
                  ref.invalidate(mediaTrackingListProvider);
                  ref.invalidate(trackingListProvider);
                },
              ),
            );
          }
          return ListView.separated(
            itemCount: visible.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final e = visible[i];
              final cover = e.coverImageUrl;
              final total = e.totalProgress;
              return ListTile(
                leading: cover == null
                    ? Icon(
                        e.isManga
                            ? Icons.menu_book_outlined
                            : Icons.movie_outlined,
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: CachedNetworkImage(
                          imageUrl: cover,
                          width: 44,
                          height: 60,
                          fit: BoxFit.cover,
                        ),
                      ),
                title: Text(e.displayTitle),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${e.progressLabel} ${e.progress}'
                      '${total != null ? '/$total' : ''}'
                      '${e.score != null ? ' - ${e.score!.toStringAsFixed(1)}/10' : ''}',
                    ),
                    TrackingProgressBar(entry: e),
                    if (e.startedAt != null || e.finishedAt != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          _dateRange(e),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                  ],
                ),
                onTap: () => context.push(
                  e.isManga ? '/manga/${e.anilistId}' : '/anime/${e.anilistId}',
                ),
                onLongPress: () => showEditTrackingSheet(context, e),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      tooltip: '+1 ${e.isManga ? 'chapter' : 'episode'}',
                      onPressed: () async {
                        try {
                          await ref
                              .read(trackingRepositoryProvider)
                              .update(e.id, progress: e.progress + 1);
                          ref.invalidate(mediaTrackingListProvider);
                          ref.invalidate(trackingListProvider);
                        } catch (err) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(err.toString())),
                            );
                          }
                        }
                      },
                    ),
                    PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'edit') {
                          await showEditTrackingSheet(context, e);
                        } else if (v == 'delete') {
                          await ref
                              .read(trackingRepositoryProvider)
                              .delete(e.id);
                          ref.invalidate(mediaTrackingListProvider);
                          ref.invalidate(trackingListProvider);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Remove')),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
        error: (e, _) => Center(child: Text(e.toString())),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _TrackingGridTile extends ConsumerWidget {
  const _TrackingGridTile({required this.entry, required this.onChanged});

  final TrackingEntry entry;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = entry.totalProgress;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => context.push(
        entry.isManga
            ? '/manga/${entry.anilistId}'
            : '/anime/${entry.anilistId}',
      ),
      onLongPress: () => showEditTrackingSheet(context, entry),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: entry.coverImageUrl == null
                  ? ColoredBox(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      child: Center(
                        child: Icon(
                          entry.isManga
                              ? Icons.menu_book_outlined
                              : Icons.movie_outlined,
                        ),
                      ),
                    )
                  : CachedNetworkImage(
                      imageUrl: entry.coverImageUrl!,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            entry.displayTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
          Text(
            '${entry.progressLabel} ${entry.progress}'
            '${total != null ? '/$total' : ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
