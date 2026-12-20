import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../anime/data/anime_repository.dart';
import '../../../anime/domain/models/anime.dart';
import '../../../auth/domain/models/user.dart';

final _showcaseProvider =
    FutureProvider.autoDispose.family<List<AnimeSummary>, List<int>>(
        (ref, ids) async {
  if (ids.isEmpty) return const [];
  final repo = ref.read(animeRepositoryProvider);
  final results = await Future.wait(
    ids.map((id) => repo.detail(id).then((d) => AnimeSummary(
          anilistId: d.anilistId,
          titleEnglish: d.titleEnglish,
          titleRomaji: d.titleRomaji,
          coverImageUrl: d.coverImageUrl,
        ))),
  );
  return results;
});

/// Horizontal strip of up to 8 showcase anime pinned by the user.
class ShowcaseAnimeSection extends ConsumerWidget {
  const ShowcaseAnimeSection({super.key, required this.user});

  final User user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (user.showcaseAnimeIds.isEmpty) return const SizedBox.shrink();
    final async = ref.watch(_showcaseProvider(user.showcaseAnimeIds));
    return async.when(
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text('Showcase',
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            SizedBox(
              height: 130,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final a = items[i];
                  return GestureDetector(
                    onTap: () => context.push('/anime/${a.anilistId}'),
                    child: SizedBox(
                      width: 80,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: a.coverImageUrl == null
                                  ? const ColoredBox(
                                      color: Color(0xFFE0E0E0),
                                      child: Center(
                                          child: Icon(Icons.movie_outlined,
                                              size: 24)),
                                    )
                                  : CachedNetworkImage(
                                      imageUrl: a.coverImageUrl!,
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            a.displayTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
        );
      },
      error: (_, __) => const SizedBox.shrink(),
      loading: () => const SizedBox.shrink(),
    );
  }
}
