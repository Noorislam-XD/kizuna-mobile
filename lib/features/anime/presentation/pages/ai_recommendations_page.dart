import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../recommendations/data/kizuna_recommendation_repository.dart';
import '../../../recommendations/domain/models/kizuna_recommendation.dart';
import '../../data/anime_repository.dart';
import '../../../manga/data/manga_repository.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';

final picksProvider = FutureProvider.autoDispose
    .family<List<KizunaRecommendation>, bool>((ref, isManga) async {
      final user = ref.watch(authControllerProvider).valueOrNull;
      if (user == null) return [];
      if (user.isPremium) {
        return ref
            .read(kizunaRecommendationRepositoryProvider)
            .personalized(mediaType: isManga ? 'manga' : 'anime');
      }
      if (isManga) {
        final page = await ref
            .read(mangaRepositoryProvider)
            .myRecommendations();
        return [
          for (final item in page.items)
            KizunaRecommendation(
              title: item.displayTitle,
              type: 'Manga',
              year: item.startYear,
              mediaType: 'manga',
              genres: item.genres,
              anilistId: item.anilistId,
              matchScore: 0,
              reason: '',
            ),
        ];
      }
      final page = await ref.read(animeRepositoryProvider).myRecommendations();
      return [
        for (final item in page.items)
          KizunaRecommendation(
            title: item.displayTitle,
            type: 'Anime',
            year: item.seasonYear,
            mediaType: 'anime',
            genres: item.genres,
            anilistId: item.anilistId,
            matchScore: 0,
            reason: '',
          ),
      ];
    });

class AiRecommendationsPage extends ConsumerWidget {
  const AiRecommendationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plus =
        ref.watch(authControllerProvider).valueOrNull?.isPremium ?? false;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(plus ? 'Kizuna Ni · Plus' : 'For You'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Anime'),
              Tab(text: 'Manga'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _RecommendationsTab(isManga: false),
            _RecommendationsTab(isManga: true),
          ],
        ),
      ),
    );
  }
}

class _RecommendationsTab extends ConsumerWidget {
  const _RecommendationsTab({required this.isManga});

  final bool isManga;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picks = picksProvider(isManga);
    final plus =
        ref.watch(authControllerProvider).valueOrNull?.isPremium ?? false;
    return ref
        .watch(picks)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(
            child: TextButton.icon(
              onPressed: () => ref.invalidate(picks),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry recommendations'),
            ),
          ),
          data: (items) => RefreshIndicator(
            onRefresh: () async {
              try {
                await ref.refresh(picks.future).then<void>((_) {});
              } catch (_) {
                /* Retry above */
              }
            },
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: items.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, index) {
                if (index > 0) {
                  return _RecommendationCard(item: items[index - 1]);
                }
                if (items.isEmpty) return _EmptyState(isManga: isManga);
                return Text(
                  plus
                      ? 'Ranked by Kizuna Ni using your activity.'
                      : 'Catalogue picks based on your completed titles when available. Finish a title to help tune this list.',
                );
              },
            ),
          ),
        );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({required this.item});

  final KizunaRecommendation item;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final subtitleParts = [
      item.type,
      if (item.year != null) item.year.toString(),
    ];
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: item.anilistId == null
            ? null
            : () => context.push(
                item.mediaType == 'manga'
                    ? '/manga/${item.anilistId}'
                    : '/anime/${item.anilistId}',
              ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.displayTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (item.englishTitle != null &&
                            item.englishTitle != item.title)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          subtitleParts.join(' - '),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (item.reason.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        child: Text(
                          item.matchScore.toStringAsFixed(1),
                          style: TextStyle(
                            color: colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (item.reason.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  item.reason,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              if (item.genres.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: item.genres.take(4).map((genre) {
                    return Chip(
                      label: Text(genre),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.isManga});

  final bool isManga;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_awesome,
              size: 56,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'No ${isManga ? "manga" : "anime"} picks yet',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Complete a title in your library, then pull to refresh.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
