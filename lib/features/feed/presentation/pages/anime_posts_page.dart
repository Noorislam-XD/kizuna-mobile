import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../anime/data/anime_repository.dart';
import '../../data/feed_repository.dart';
import '../../domain/models/post.dart';
import '../widgets/post_card.dart';

final _animePostsPageProvider =
    FutureProvider.autoDispose.family<List<Post>, int>((ref, anilistId) async {
  final page =
      await ref.read(feedRepositoryProvider).byAnime(anilistId, limit: 50);
  return page.items;
});

final _animeTitleProvider =
    FutureProvider.autoDispose.family<String, int>((ref, anilistId) async {
  final detail = await ref.read(animeRepositoryProvider).detail(anilistId);
  return detail.displayTitle;
});

/// Full-screen list of posts tagged with a specific anime.
class AnimePostsPage extends ConsumerWidget {
  const AnimePostsPage({super.key, required this.anilistId});

  final int anilistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final titleAsync = ref.watch(_animeTitleProvider(anilistId));
    final postsAsync = ref.watch(_animePostsPageProvider(anilistId));
    return Scaffold(
      appBar: AppBar(
        title: titleAsync.when(
          data: (t) => Text(t, maxLines: 1, overflow: TextOverflow.ellipsis),
          error: (_, __) => const Text('Posts'),
          loading: () => const Text('Posts'),
        ),
      ),
      body: postsAsync.when(
        data: (posts) {
          if (posts.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('No posts about this anime yet.'),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () => context.push('/anime/$anilistId'),
                    child: const Text('Be the first to post'),
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async =>
                ref.refresh(_animePostsPageProvider(anilistId)),
            child: ListView.builder(
              itemCount: posts.length,
              itemBuilder: (_, i) => PostCard(
                post: posts[i],
                onChanged: () =>
                    ref.invalidate(_animePostsPageProvider(anilistId)),
              ),
            ),
          );
        },
        error: (e, _) => Center(child: Text(e.toString())),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}
