import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/tracking_repository.dart';
import '../../domain/models/tracking_entry.dart';
import '../widgets/tracking_progress_bar.dart';

final _userTrackingProvider = FutureProvider.autoDispose
    .family<List<TrackingEntry>, (String, TrackingStatus?)>((ref, args) async {
  final (username, status) = args;
  final page = await ref
      .read(trackingRepositoryProvider)
      .byUser(username, status: status, limit: 100);
  return page.items;
});

/// Full public tracking list for a given user, browseable by status tab.
class UserTrackingPage extends ConsumerStatefulWidget {
  const UserTrackingPage({super.key, required this.username});

  final String username;

  @override
  ConsumerState<UserTrackingPage> createState() => _UserTrackingPageState();
}

class _UserTrackingPageState extends ConsumerState<UserTrackingPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  static const _statuses = [
    null,
    TrackingStatus.watching,
    TrackingStatus.completed,
    TrackingStatus.planning,
    TrackingStatus.paused,
    TrackingStatus.dropped,
  ];

  static const _labels = [
    'All',
    'Watching',
    'Completed',
    'Planning',
    'Paused',
    'Dropped'
  ];

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: _statuses.length, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('@${widget.username}\'s Anime List'),
        bottom: TabBar(
          controller: _tab,
          isScrollable: true,
          tabs: [for (final l in _labels) Tab(text: l)],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          for (final s in _statuses)
            _TrackingTab(username: widget.username, status: s),
        ],
      ),
    );
  }
}

class _TrackingTab extends ConsumerWidget {
  const _TrackingTab({required this.username, required this.status});

  final String username;
  final TrackingStatus? status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_userTrackingProvider((username, status)));
    return RefreshIndicator(
      onRefresh: () async =>
          ref.refresh(_userTrackingProvider((username, status)).future),
      child: async.when(
        data: (entries) {
          if (entries.isEmpty) {
            return const Center(child: Text('Nothing here yet.'));
          }
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 0.58,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: entries.length,
            itemBuilder: (_, i) {
              final e = entries[i];
              final cover = e.anime?.coverImageUrl;
              return GestureDetector(
                onTap: () => context.push('/anime/${e.anilistId}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            cover == null
                                ? const ColoredBox(
                                    color: Color(0xFFE0E0E0),
                                    child: Center(
                                        child: Icon(Icons.movie_outlined,
                                            size: 28)),
                                  )
                                : CachedNetworkImage(
                                    imageUrl: cover, fit: BoxFit.cover),
                            if (e.score != null)
                              Positioned(
                                bottom: 4,
                                right: 4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    e.score!.toStringAsFixed(1),
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    TrackingProgressBar(entry: e),
                    const SizedBox(height: 2),
                    Text(
                      e.anime?.displayTitle ?? '—',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10),
                      textAlign: TextAlign.center,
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
