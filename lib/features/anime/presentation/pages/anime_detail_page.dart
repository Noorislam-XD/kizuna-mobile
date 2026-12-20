import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/anime_repository.dart';
import '../../domain/models/anime.dart';
import '../../../feed/data/feed_repository.dart';
import '../../../feed/domain/models/post.dart';
import '../../../tracking/data/tracking_repository.dart';
import '../../../tracking/domain/models/tracking_entry.dart';
import '../../../achievements/data/achievement_repository.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../widgets/save_to_collection_button.dart';

final animePostsProvider =
    FutureProvider.autoDispose.family<List<Post>, int>((ref, anilistId) async {
  final page = await ref.read(feedRepositoryProvider).byAnime(anilistId, limit: 5);
  return page.items;
});

final _currentTrackingProvider =
    FutureProvider.autoDispose.family<TrackingEntry?, int>((ref, id) {
  return ref.read(trackingRepositoryProvider).byAnilistId(id);
});

final _animeDetailProvider =
    FutureProvider.autoDispose.family<AnimeDetail, int>((ref, anilistId) {
  return ref.read(animeRepositoryProvider).detail(anilistId);
});

class AnimeDetailPage extends ConsumerWidget {
  const AnimeDetailPage({super.key, required this.anilistId});

  final int anilistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_animeDetailProvider(anilistId));
    return async.when(
      data: (anime) => _DetailView(anime: anime),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(e.toString())),
      ),
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator.adaptive()),
      ),
    );
  }
}

class _DetailView extends ConsumerStatefulWidget {
  const _DetailView({required this.anime});

  final AnimeDetail anime;

  @override
  ConsumerState<_DetailView> createState() => _DetailViewState();
}

class _DetailViewState extends ConsumerState<_DetailView> {
  bool _isSynopsisExpanded = false;
  final TextEditingController _postController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  bool _isPosting = false;
  bool _isSavingNotes = false;

  @override
  void dispose() {
    _postController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String _cleanHtml(String html) {
    return html
        .replaceAll(RegExp(r'<br\s*/?>'), '\n')
        .replaceAll(RegExp(r'<i>'), '_')
        .replaceAll(RegExp(r'</i>'), '_')
        .replaceAll(RegExp(r'<b>'), '**')
        .replaceAll(RegExp(r'</b>'), '**')
        .replaceAll(RegExp(r'<[^>]*>'), '');
  }

  Color _getGenreColor(String genre) {
    switch (genre.toLowerCase()) {
      case 'action':
        return Colors.red;
      case 'adventure':
        return Colors.green;
      case 'comedy':
        return Colors.orange;
      case 'drama':
        return Colors.blue;
      case 'fantasy':
        return Colors.purple;
      case 'romance':
        return Colors.pink;
      case 'sci-fi':
        return Colors.teal;
      case 'thriller':
        return Colors.deepOrange;
      case 'mystery':
        return Colors.indigo;
      case 'slice of life':
        return Colors.lightGreen;
      case 'supernatural':
        return Colors.deepPurple;
      default:
        return Colors.deepPurpleAccent;
    }
  }

  Future<void> _pickStatus(BuildContext context, TrackingEntry? entry) async {
    final status = await showModalBottomSheet<TrackingStatus>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Update status',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final s in TrackingStatus.values)
              ListTile(
                leading: const Icon(Icons.circle_outlined),
                title: Text(s.label),
                onTap: () => Navigator.of(context).pop(s),
              ),
          ],
        ),
      ),
    );
    if (status == null || !mounted) return;
    await _updateTracking(status: status, progress: entry?.progress ?? 0);
  }

  Future<void> _updateTracking({
    TrackingStatus? status,
    int? progress,
    double? score,
    String? notes,
  }) async {
    final trackingAsync = ref.read(_currentTrackingProvider(widget.anime.anilistId));
    final entry = trackingAsync.valueOrNull;
    final repo = ref.read(trackingRepositoryProvider);

    try {
      if (entry == null) {
        await repo.upsert(
          anilistId: widget.anime.anilistId,
          status: status ?? TrackingStatus.watching,
          progress: progress ?? 0,
          score: score,
          notes: notes,
        );
      } else {
        await repo.upsert(
          anilistId: widget.anime.anilistId,
          status: status ?? entry.status,
          progress: progress ?? entry.progress,
          score: score ?? entry.score,
          notes: notes ?? entry.notes,
        );
      }
      ref.invalidate(_currentTrackingProvider(widget.anime.anilistId));
      ref.invalidate(mediaTrackingListProvider);
      ref.invalidate(myAchievementProgressProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update tracking: $e')),
        );
      }
    }
  }

  Future<void> _submitPost() async {
    final text = _postController.text.trim();
    if (text.isEmpty) return;

    setState(() => _isPosting = true);
    try {
      await ref.read(feedRepositoryProvider).create(
            body: text,
            relatedAnilistId: widget.anime.anilistId,
          );
      _postController.clear();
      ref.invalidate(animePostsProvider(widget.anime.anilistId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Discussion post created!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to post: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isPosting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final anime = widget.anime;
    final trackingAsync = ref.watch(_currentTrackingProvider(anime.anilistId));

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // 1. Cinematic Hero Header (SliverAppBar + Parallax Background)
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  anime.bannerImageUrl != null
                      ? CachedNetworkImage(
                          imageUrl: anime.bannerImageUrl!,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => Container(color: colors.primary.withValues(alpha: 0.1)),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [colors.primaryContainer, colors.surface],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                        ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.2),
                            theme.scaffoldBackgroundColor,
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    bottom: 16,
                    right: 16,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (anime.coverImageUrl != null)
                          Hero(
                            tag: 'cover_${anime.anilistId}',
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: CachedNetworkImage(
                                imageUrl: anime.coverImageUrl!,
                                width: 90,
                                height: 130,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                anime.displayTitle,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: colors.onSurface,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (anime.titleNative != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  anime.titleNative!,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  if (anime.format != null)
                                    _buildSmallBadge(anime.format!, colors.secondaryContainer, colors.onSecondaryContainer),
                                  if (anime.episodes != null)
                                    _buildSmallBadge('${anime.episodes} eps', colors.tertiaryContainer, colors.onTertiaryContainer),
                                  if (anime.seasonYear != null)
                                    _buildSmallBadge('${anime.seasonYear}', colors.surfaceContainerHighest, colors.onSurfaceVariant),
                                  if (anime.averageScore != null)
                                    _buildSmallBadge('${(anime.averageScore! / 10).toStringAsFixed(1)} ★', Colors.amber[700]!.withValues(alpha: 0.2), Colors.amber[900]!),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 2. User Tracking Card (Glassmorphic look container)
                  trackingAsync.when(
                    data: (entry) {
                      if (entry == null) {
                        return _buildNotTrackingCard(colors);
                      }
                      _notesController.text = entry.notes ?? '';
                      return _buildActiveTrackingCard(entry, colors);
                    },
                    error: (_, __) => _buildNotTrackingCard(colors),
                    loading: () => const Center(child: CircularProgressIndicator.adaptive()),
                  ),
                  const SizedBox(height: 24),

                  // 3. Synopsis Section
                  if (anime.description != null && anime.description!.isNotEmpty) ...[
                    Text('Synopsis', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnimatedSize(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeInOut,
                          child: Text(
                            _cleanHtml(anime.description!),
                            maxLines: _isSynopsisExpanded ? null : 4,
                            overflow: _isSynopsisExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                          ),
                        ),
                        TextButton(
                          onPressed: () => setState(() => _isSynopsisExpanded = !_isSynopsisExpanded),
                          style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero),
                          child: Text(_isSynopsisExpanded ? 'Read Less' : 'Read More'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 4. Genre/Theme Chips
                  if (anime.genres.isNotEmpty) ...[
                    Text('Genres', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: anime.genres.map((g) => _buildGenreChip(g)).toList(),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 6. Next Episode Countdown Timer
                  if (anime.nextAiringEpisode != null) ...[
                    _AiringCountdownCard(nextEpisode: anime.nextAiringEpisode!),
                    const SizedBox(height: 24),
                  ],

                  // 5. Character Carousel
                  if (anime.characters.isNotEmpty) ...[
                    Text('Characters', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 180,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: anime.characters.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, idx) {
                          final char = anime.characters[idx];
                          final name = char.node?.name?.userPreferred ?? char.node?.name?.full ?? 'Unknown';
                          final img = char.node?.image?.large ?? char.node?.image?.medium;
                          final role = char.role ?? 'Supporting';
                          return SizedBox(
                            width: 90,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: img != null
                                      ? CachedNetworkImage(
                                          imageUrl: img,
                                          height: 110,
                                          width: 90,
                                          fit: BoxFit.cover,
                                        )
                                      : Container(color: colors.surfaceContainerHighest, height: 110, width: 90),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  name,
                                  style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: role == 'MAIN'
                                        ? colors.primary.withValues(alpha: 0.1)
                                        : colors.onSurface.withValues(alpha: 0.05),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: role == 'MAIN'
                                          ? colors.primary.withValues(alpha: 0.3)
                                          : colors.onSurface.withValues(alpha: 0.1),
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    role == 'MAIN' ? 'MAIN' : 'SUPPORTING',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontSize: 8,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.5,
                                      color: role == 'MAIN'
                                          ? colors.primary
                                          : colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 6. Streaming Section (Episodes)
                  if (anime.streamingEpisodes.isNotEmpty) ...[
                    Text('Streaming Platforms', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: anime.streamingEpisodes.map((ep) {
                        return ActionChip(
                          avatar: const Icon(Icons.link, size: 14),
                          label: Text(ep.site ?? 'Watch'),
                          onPressed: () {
                            if (ep.url != null) {
                              // We could launchUrl here, but since launch_url is not in dependencies,
                              // we can copy link to clipboard or show a snackbar with URL
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Watch link: ${ep.url}')),
                              );
                            }
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 9. Statistics Section (Status + Score charts)
                  if (anime.stats != null) ...[
                    Text('Statistics', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    Text('Score Distribution', style: theme.textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    _ScoreDistributionChart(stats: anime.stats!),
                    const SizedBox(height: 16),
                    Text('Status Distribution', style: theme.textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    _StatusDistributionBar(stats: anime.stats!),
                    const SizedBox(height: 24),
                  ],

                  // 10. Related Media
                  if (anime.relations.isNotEmpty) ...[
                    Text('Related Media', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 175,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: anime.relations.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, idx) {
                          final rel = anime.relations[idx];
                          final node = rel.node;
                          if (node == null) return const SizedBox.shrink();
                          final title = node.displayTitle;
                          final img = node.coverImageUrl;
                          final relationType = rel.relationType ?? 'Other';
                          return InkWell(
                            onTap: () {
                              if (node.type?.toLowerCase() == 'manga') {
                                context.push('/manga/${node.id}');
                              } else {
                                context.push('/anime/${node.id}');
                              }
                            },
                            child: SizedBox(
                              width: 90,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Stack(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: img != null
                                            ? CachedNetworkImage(
                                                imageUrl: img,
                                                height: 110,
                                                width: 90,
                                                fit: BoxFit.cover,
                                              )
                                            : Container(color: colors.surfaceContainerHighest, height: 110, width: 90),
                                      ),
                                      Positioned(
                                        top: 4,
                                        left: 4,
                                        right: 4,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(alpha: 0.7),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            _formatRelationType(relationType),
                                            style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                                            textAlign: TextAlign.center,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    title,
                                    style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 11. Achievement Hooks Card
                  const _AchievementProgressCard(isManga: false),
                  const SizedBox(height: 24),

                  // 8. Recommendation Carousel
                  if (anime.recommendations.isNotEmpty) ...[
                    Text('Recommended for You', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 165,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: anime.recommendations.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, idx) {
                          final rec = anime.recommendations[idx].mediaRecommendation;
                          if (rec == null) return const SizedBox.shrink();
                          final title = rec.displayTitle;
                          final img = rec.coverImageUrl;
                          return InkWell(
                            onTap: () => context.push('/anime/${rec.id}'),
                            child: SizedBox(
                              width: 90,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: img != null
                                        ? CachedNetworkImage(
                                            imageUrl: img,
                                            height: 110,
                                            width: 90,
                                            fit: BoxFit.cover,
                                          )
                                        : Container(color: colors.surfaceContainerHighest, height: 110, width: 90),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    title,
                                    style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 7. Community Discussion Feed
                  Text('Community Discussion', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  // Write new post form
                  ref.watch(authControllerProvider).when(
                        data: (user) {
                          if (user == null) return const SizedBox.shrink();
                          return Card(
                            elevation: 0,
                            color: colors.surfaceContainerLow,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12.0),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    child: Text(user.username[0].toUpperCase()),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextField(
                                      controller: _postController,
                                      decoration: const InputDecoration(
                                        hintText: 'Share your thoughts on this show...',
                                        border: InputBorder.none,
                                        filled: false,
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _isPosting
                                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator.adaptive(strokeWidth: 2))
                                      : IconButton(
                                          onPressed: _submitPost,
                                          icon: const Icon(Icons.send),
                                          color: colors.primary,
                                        ),
                                ],
                              ),
                            ),
                          );
                        },
                        error: (_, __) => const SizedBox.shrink(),
                        loading: () => const SizedBox.shrink(),
                      ),
                  const SizedBox(height: 12),
                  _AnimePostsSection(anilistId: anime.anilistId),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmallBadge(String label, Color bg, Color text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(color: text, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildGenreChip(String genre) {
    final genreColor = _getGenreColor(genre);
    return ActionChip(
      backgroundColor: genreColor.withValues(alpha: 0.08),
      side: BorderSide(color: genreColor.withValues(alpha: 0.3), width: 1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      label: Text(
        genre,
        style: TextStyle(
          color: genreColor,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
      onPressed: () {
        context.push('/search?genre=${Uri.encodeComponent(genre)}');
      },
    );
  }

  Widget _buildNotTrackingCard(ColorScheme colors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          const Icon(Icons.bookmark_add_outlined, size: 36, color: Colors.grey),
          const SizedBox(height: 12),
          const Text(
            'Keep track of your progress',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Save to your profile, rate, and unlock achievements.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _pickStatus(context, null),
            icon: const Icon(Icons.add),
            label: const Text('Start Tracking'),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveTrackingCard(TrackingEntry entry, ColorScheme colors) {
    final maxEpisodes = widget.anime.episodes ?? 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header / Status
          Row(
            children: [
              Icon(Icons.bookmark, color: colors.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'My Track Status',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _pickStatus(context, entry),
                icon: const Icon(Icons.keyboard_arrow_down, size: 16),
                label: Text(entry.status.label),
              ),
            ],
          ),
          const Divider(),
          const SizedBox(height: 8),

          // Progress
          Row(
            children: [
              Text('Progress', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('${entry.progress} / ${maxEpisodes > 0 ? maxEpisodes : "?"} ep'),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Slider(
                  value: entry.progress.toDouble(),
                  min: 0,
                  max: maxEpisodes > 0 ? maxEpisodes.toDouble() : 100,
                  divisions: maxEpisodes > 0 ? maxEpisodes : 100,
                  onChanged: (val) => _updateTracking(progress: val.toInt()),
                ),
              ),
              IconButton(
                onPressed: entry.progress <= 0 ? null : () => _updateTracking(progress: entry.progress - 1),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              IconButton(
                onPressed: maxEpisodes > 0 && entry.progress >= maxEpisodes
                    ? null
                    : () => _updateTracking(progress: entry.progress + 1),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Rating Score Slider
          Row(
            children: [
              Text('Score', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              const Spacer(),
              Text(entry.score != null ? '${entry.score!.toStringAsFixed(1)} / 10' : 'No rating yet'),
            ],
          ),
          Slider(
            value: entry.score ?? 0.0,
            min: 0.0,
            max: 10.0,
            divisions: 20,
            onChanged: (val) => _updateTracking(score: val == 0.0 ? null : val),
          ),
          const SizedBox(height: 8),

          // Notes expander/field
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              title: Text(
                entry.notes != null && entry.notes!.isNotEmpty ? 'Edit Private Notes' : 'Add Private Notes',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(color: colors.primary, fontWeight: FontWeight.bold),
              ),
              tilePadding: EdgeInsets.zero,
              children: [
                TextField(
                  controller: _notesController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Add private thoughts, notes, where you watched it...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: _isSavingNotes
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator.adaptive(strokeWidth: 2))
                      : OutlinedButton(
                          onPressed: () async {
                            setState(() => _isSavingNotes = true);
                            await _updateTracking(notes: _notesController.text.trim());
                            if (mounted) {
                              setState(() => _isSavingNotes = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Notes saved!')),
                              );
                            }
                          },
                          child: const Text('Save Notes'),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SaveToCollectionButton(
            anilistId: widget.anime.anilistId,
            animeTitle: widget.anime.displayTitle,
          ),
        ],
      ),
    );
  }

  String _formatRelationType(String rt) {
    return rt.replaceAll('_', ' ').toLowerCase().split(' ').map((e) => e.isEmpty ? '' : e[0].toUpperCase() + e.substring(1)).join(' ');
  }
}

class _AiringCountdownCard extends StatefulWidget {
  const _AiringCountdownCard({required this.nextEpisode});
  final NextAiringEpisode nextEpisode;

  @override
  State<_AiringCountdownCard> createState() => _AiringCountdownCardState();
}

class _AiringCountdownCardState extends State<_AiringCountdownCard> {
  late Duration _timeLeft;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timeLeft = Duration(seconds: widget.nextEpisode.timeUntilAiring);
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timeLeft.inSeconds <= 0) {
        timer.cancel();
      } else {
        setState(() {
          _timeLeft = _timeLeft - const Duration(seconds: 1);
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_timeLeft.inSeconds <= 0) return const SizedBox.shrink();

    final days = _timeLeft.inDays;
    final hours = _timeLeft.inHours.remainder(24);
    final minutes = _timeLeft.inMinutes.remainder(60);
    final seconds = _timeLeft.inSeconds.remainder(60);

    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.primaryContainer, colors.secondaryContainer.withValues(alpha: 0.5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.alarm_on, color: colors.onPrimaryContainer, size: 28),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Episode ${widget.nextEpisode.episode} Airing Countdown',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${days}d ${hours}h ${minutes}m ${seconds}s',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: colors.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusDistributionBar extends StatelessWidget {
  const _StatusDistributionBar({required this.stats});
  final MediaStats stats;

  @override
  Widget build(BuildContext context) {
    final list = stats.statusDistribution;
    if (list.isEmpty) return const SizedBox.shrink();

    final total = list.fold<int>(0, (sum, e) => sum + (e.amount ?? 0));
    if (total == 0) return const SizedBox.shrink();

    final colors = Theme.of(context).colorScheme;
    final Map<String, Color> statusColors = {
      'watching': colors.primary,
      'completed': Colors.green,
      'planning': colors.tertiary,
      'paused': Colors.amber,
      'dropped': Colors.red,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 12,
            child: Row(
              children: [
                for (final item in list)
                  if ((item.amount ?? 0) > 0)
                    Expanded(
                      flex: item.amount!,
                      child: Container(
                        color: statusColors[item.status?.toLowerCase()] ?? Colors.grey,
                      ),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            for (final item in list)
              if ((item.amount ?? 0) > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: statusColors[item.status?.toLowerCase()] ?? Colors.grey,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_formatLabel(item.status ?? "")}: ${item.amount}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
          ],
        ),
      ],
    );
  }

  String _formatLabel(String status) {
    if (status.isEmpty) return '';
    return status[0].toUpperCase() + status.substring(1).toLowerCase();
  }
}

class _ScoreDistributionChart extends StatelessWidget {
  const _ScoreDistributionChart({required this.stats});
  final MediaStats stats;

  @override
  Widget build(BuildContext context) {
    final list = stats.scoreDistribution;
    if (list.isEmpty) return const SizedBox.shrink();

    final Map<int, int> scoresMap = {
      for (final e in list)
        if (e.score != null && e.amount != null) e.score!: e.amount!
    };

    final maxAmount = list.fold<int>(0, (max, e) => (e.amount ?? 0) > max ? e.amount! : max);
    if (maxAmount == 0) return const SizedBox.shrink();

    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 125,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (int score = 10; score <= 100; score += 10)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Builder(
                      builder: (context) {
                        final amount = scoresMap[score] ?? 0;
                        final double percentage = amount / maxAmount;
                        final double height = percentage * 90;
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (amount > 0)
                              Text(
                                _formatAmount(amount),
                                style: TextStyle(fontSize: 8, color: colors.onSurfaceVariant),
                              ),
                            const SizedBox(height: 2),
                            Container(
                              height: height.clamp(2.0, 90.0),
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(alpha: 0.8),
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${score ~/ 10}',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: 8),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatAmount(int n) {
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(0)}k';
    return '$n';
  }
}

class _AchievementProgressCard extends ConsumerWidget {
  const _AchievementProgressCard({required this.isManga});
  final bool isManga;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressAsync = ref.watch(myAchievementProgressProvider);
    return progressAsync.when(
      data: (list) {
        final activeList = list.where((e) => !e.awarded).toList();
        if (activeList.isEmpty) return const SizedBox.shrink();

        final colors = Theme.of(context).colorScheme;

        return Card(
          elevation: 0,
          color: colors.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.emoji_events, color: Colors.amber[700], size: 22),
                    const SizedBox(width: 8),
                    Text(
                      'Active Achievements Progress',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: activeList.length.clamp(0, 2),
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = activeList[index];
                    final double progressPercentage = (item.currentValue / item.targetValue).clamp(0.0, 1.0);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              item.achievement.name,
                              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const Spacer(),
                            Text(
                              '${item.currentValue} / ${item.targetValue}',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progressPercentage,
                            minHeight: 6,
                            backgroundColor: colors.surfaceContainerHighest,
                            valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.achievement.description,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontSize: 10,
                                color: colors.onSurfaceVariant,
                              ),
                        ),
                      ],
                    );
                  },
                ),
                if (!isManga) ...[
                  const SizedBox(height: 12),
                  Text(
                    '💡 Tip: Complete this show to unlock milestones and level up!',
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.primary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
      error: (_, __) => const SizedBox.shrink(),
      loading: () => const SizedBox.shrink(),
    );
  }
}

class _AnimePostsSection extends ConsumerWidget {
  const _AnimePostsSection({required this.anilistId});

  final int anilistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(animePostsProvider(anilistId));
    final colors = Theme.of(context).colorScheme;

    return async.when(
      data: (posts) {
        if (posts.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Text(
                'No community discussions yet. Be the first to start the discussion!',
                style: TextStyle(color: colors.onSurfaceVariant, fontStyle: FontStyle.italic),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return Column(
          children: [
            for (final p in posts)
              Card(
                elevation: 0,
                color: colors.surfaceContainer,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: InkWell(
                  onTap: () => context.push('/posts/${p.id}'),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 14,
                              child: Text(p.author.username[0].toUpperCase()),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.author.displayName ?? p.author.username,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                  Text(
                                    '@${p.author.username}',
                                    style: TextStyle(fontSize: 10, color: colors.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (p.body != null && p.body!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            p.body!,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
      error: (e, _) => Center(child: Text('Error loading posts: $e')),
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: CircularProgressIndicator.adaptive(),
        ),
      ),
    );
  }
}
