import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/anime_repository.dart';
import '../../domain/models/anime.dart';

final _recommendationsProvider =
    FutureProvider.autoDispose<List<AnimeSummary>>((ref) async {
  final repo = ref.read(animeRepositoryProvider);
  final page = await repo.myRecommendations();
  return page.items;
});

/// Personalized anime recommendations based on the user's completed genres.
class RecommendationsPage extends ConsumerWidget {
  const RecommendationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_recommendationsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recommended For You'),
      ),
      body: async.when(
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Complete some anime to get personalized recommendations.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 0.6,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final a = items[i];
              return GestureDetector(
                onTap: () => context.push('/anime/${a.anilistId}'),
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
                                        size: 32)),
                              )
                            : CachedNetworkImage(
                                imageUrl: a.coverImageUrl!,
                                fit: BoxFit.cover),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      a.displayTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11),
                    ),
                    if (a.averageScore != null)
                      Text(
                        '${(a.averageScore! / 10).toStringAsFixed(1)} ★',
                        style: const TextStyle(
                            fontSize: 10, color: Colors.amber),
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
