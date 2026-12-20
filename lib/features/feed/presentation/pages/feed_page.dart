import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../profile/data/user_repository.dart';
import '../../data/feed_repository.dart';
import '../../domain/models/discover_feed.dart';
import '../../domain/models/post.dart';
import '../widgets/now_watching_banner.dart';
import '../widgets/post_card.dart';

final _feedSuggestedProvider = FutureProvider.autoDispose((ref) {
  return ref.read(userRepositoryProvider).suggested(limit: 10);
});

class FeedPage extends ConsumerStatefulWidget {
  const FeedPage({super.key});

  @override
  ConsumerState<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends ConsumerState<FeedPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  void _openComposer() => context.push('/posts/create');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Community'),
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'Following'),
            Tab(text: 'Discover'),
            Tab(text: 'Trending'),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => context.push('/posts/search'),
            icon: const Icon(Icons.search),
            tooltip: 'Search posts',
          ),
          IconButton(
            onPressed: () => context.push('/users'),
            icon: const Icon(Icons.people_outline),
            tooltip: 'Search users',
          ),
          IconButton(
            onPressed: _openComposer,
            icon: const Icon(Icons.add_box_outlined),
            tooltip: 'New post',
          ),
        ],
      ),
      body: TabBarView(
        controller: _tab,
        children: const [_HomeFeedTab(), _DiscoverTab(), _TrendingTab()],
      ),
    );
  }
}

class _EmptyFeed extends ConsumerWidget {
  const _EmptyFeed();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestedAsync = ref.watch(_feedSuggestedProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 32),
          const Icon(Icons.rss_feed_outlined, size: 48, color: Colors.grey),
          const SizedBox(height: 16),
          const Text(
            'Your feed is empty.\nFollow other fans to see their posts.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          suggestedAsync.when(
            data: (users) {
              if (users.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'People to follow',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 12),
                  for (final u in users)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundImage: u.avatarUrl == null
                            ? null
                            : CachedNetworkImageProvider(u.avatarUrl!),
                        child: u.avatarUrl == null
                            ? Text(u.username[0].toUpperCase())
                            : null,
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              u.displayName ?? u.username,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (u.isVerified)
                            const Padding(
                              padding: EdgeInsets.only(left: 4),
                              child: Icon(
                                Icons.verified,
                                color: Colors.blue,
                                size: 14,
                              ),
                            ),
                        ],
                      ),
                      subtitle: Text('@${u.username}'),
                      onTap: () => context.push('/user/${u.username}'),
                    ),
                ],
              );
            },
            error: (_, __) => const SizedBox.shrink(),
            loading: () => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _HomeFeedTab extends ConsumerWidget {
  const _HomeFeedTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(homeFeedProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.refresh(homeFeedProvider.future),
      child: feed.when(
        data: (posts) {
          return CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: NowWatchingBanner()),
              if (posts.isEmpty)
                const SliverFillRemaining(child: _EmptyFeed())
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => PostCard(
                      post: posts[i],
                      onChanged: () => ref.invalidate(homeFeedProvider),
                    ),
                    childCount: posts.length,
                  ),
                ),
            ],
          );
        },
        error: (e, _) => Center(child: Text(e.toString())),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

final _discoverProvider = FutureProvider.autoDispose((ref) async {
  final page = await ref.read(feedRepositoryProvider).discover();
  return page.items;
});

final _trendingProvider = FutureProvider.autoDispose((ref) async {
  final page = await ref.read(feedRepositoryProvider).trending();
  return page.items;
});

class _TrendingTab extends ConsumerWidget {
  const _TrendingTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_trendingProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.refresh(_trendingProvider.future),
      child: async.when(
        data: (posts) {
          if (posts.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Nothing trending yet.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.builder(
            itemCount: posts.length,
            itemBuilder: (_, i) {
              final p = posts[i];
              return Stack(
                children: [
                  PostCard(
                    post: p,
                    onChanged: () => ref.invalidate(_trendingProvider),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.local_fire_department,
                            size: 12,
                            color: Theme.of(
                              context,
                            ).colorScheme.onPrimaryContainer,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '#${i + 1}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(
                                context,
                              ).colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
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

class _DiscoverTab extends ConsumerWidget {
  const _DiscoverTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jikanAsync = ref.watch(jikanDiscoverProvider);
    final postsAsync = ref.watch(_discoverProvider);

    return RefreshIndicator(
      onRefresh: () async {
        try {
          await Future.wait<Object?>([
            ref.refresh(jikanDiscoverProvider.future),
            ref.refresh(_discoverProvider.future),
          ]);
        } catch (_) {
          // Each section displays its own retry control.
        }
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // â”€â”€ 1. Anime News (auto-scroll carousel) â”€â”€
          SliverToBoxAdapter(
            child: jikanAsync.maybeWhen(
              data: (feed) {
                final news = feed.sections
                    .expand((s) => s.items)
                    .where((i) => i.isNews)
                    .toList();
                return news.isEmpty
                    ? const SizedBox.shrink()
                    : _NewsCarousel(items: news);
              },
              orElse: () => const SizedBox.shrink(),
            ),
          ),

          // â”€â”€ 2. Community Posts (horizontal scroll) â”€â”€
          SliverToBoxAdapter(
            child: postsAsync.maybeWhen(
              data: (posts) => posts.isEmpty
                  ? const SizedBox.shrink()
                  : _PostsDiscoveryRow(
                      posts: posts,
                      onChanged: () => ref.invalidate(_discoverProvider),
                    ),
              error: (_, __) => TextButton(
                onPressed: () => ref.invalidate(_discoverProvider),
                child: const Text('Retry community posts'),
              ),
              orElse: () => const SizedBox.shrink(),
            ),
          ),

          // â”€â”€ 3. Anime sections (horizontal scroll, load-more at bottom) â”€â”€
          SliverToBoxAdapter(
            child: jikanAsync.when(
              data: (feed) {
                final anime = feed.sections
                    .map(
                      (s) => JikanDiscoverSection(
                        title: s.title,
                        subtitle: s.subtitle,
                        items: s.items.where((i) => !i.isNews).toList(),
                      ),
                    )
                    .where((s) => s.items.isNotEmpty)
                    .toList();
                if (anime.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No titles available yet.')),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _SectionHeader(
                      icon: Icons.movie_filter_outlined,
                      title: 'Anime',
                      label: 'KIZUNA catalogue',
                    ),
                    for (final section in anime)
                      _AnimeSection(section: section),
                    if (feed.hasNext) _MoreTitles(key: ValueKey(feed.page)),
                    const SizedBox(height: 24),
                  ],
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(jikanDiscoverProvider),
                  child: const Text('Retry catalogue'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MoreTitles extends ConsumerStatefulWidget {
  const _MoreTitles({super.key});
  @override
  ConsumerState<_MoreTitles> createState() => _MoreTitlesState();
}

class _MoreTitlesState extends ConsumerState<_MoreTitles> {
  bool busy = false;
  bool failed = false;

  Future<void> load() async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await ref.read(jikanDiscoverProvider.notifier).loadMore();
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: OutlinedButton.icon(
      icon: busy
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(failed ? Icons.refresh : Icons.expand_more),
      label: Text(
        busy
            ? 'Loading titles…'
            : failed
            ? 'Retry loading titles'
            : 'Load more anime',
      ),
      onPressed: busy ? null : load,
    ),
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.icon, required this.title, this.label});

  final IconData icon;
  final String title;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: cs.primary),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (label != null)
                Text(
                  label!,
                  style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// â”€â”€â”€ News carousel (auto-advancing) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _NewsCarousel extends StatefulWidget {
  const _NewsCarousel({required this.items});
  final List<JikanDiscoverItem> items;

  @override
  State<_NewsCarousel> createState() => _NewsCarouselState();
}

class _NewsCarouselState extends State<_NewsCarousel> {
  late final PageController _ctrl = PageController(
    viewportFraction: 0.88,
    initialPage: 0,
  );
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || widget.items.isEmpty) return;
      final next = (_page + 1) % widget.items.length;
      _ctrl.animateToPage(
        next,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final count = widget.items.length;
    final dotCount = count.clamp(0, 8);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // â”€â”€ Header â”€â”€
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF3B30).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 7, color: Color(0xFFFF3B30)),
                    SizedBox(width: 4),
                    Text(
                      'LIVE',
                      style: TextStyle(
                        color: Color(0xFFFF3B30),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Anime News',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),

        // â”€â”€ PageView â”€â”€
        SizedBox(
          height: 180,
          child: PageView.builder(
            controller: _ctrl,
            itemCount: count,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => _NewsCard(item: widget.items[i]),
          ),
        ),

        // â”€â”€ Dots â”€â”€
        const SizedBox(height: 10),
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(dotCount, (i) {
              final active = (_page % dotCount) == i;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active
                      ? cs.primary
                      : cs.outline.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard({required this.item});
  final JikanDiscoverItem item;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: cs.surfaceContainerHigh,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (item.imageUrl != null)
            CachedNetworkImage(
              imageUrl: item.imageUrl!,
              fit: BoxFit.cover,
              placeholder: (_, __) =>
                  ColoredBox(color: cs.surfaceContainerHigh),
              errorWidget: (_, __, ___) => const SizedBox.shrink(),
            ),
          // Gradient overlay
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xCC000000)],
                stops: [0.3, 1.0],
              ),
            ),
          ),
          // Text content
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (item.animeTitle != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    margin: const EdgeInsets.only(bottom: 5),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      item.animeTitle!,
                      style: TextStyle(
                        color: cs.onPrimary,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                Text(
                  item.title,
                  style: tt.titleSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (item.excerpt != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      item.excerpt!,
                      style: tt.bodySmall?.copyWith(color: Colors.white70),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

// â”€â”€â”€ Community Posts row (horizontal) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _PostsDiscoveryRow extends StatelessWidget {
  const _PostsDiscoveryRow({required this.posts, required this.onChanged});
  final List<Post> posts;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          icon: Icons.forum_outlined,
          title: 'Community Posts',
          label: 'See what fans are saying',
        ),
        SizedBox(
          height: 168,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: posts.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) =>
                _CompactPostCard(post: posts[i], onChanged: onChanged),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _CompactPostCard extends ConsumerStatefulWidget {
  const _CompactPostCard({required this.post, required this.onChanged});
  final Post post;
  final VoidCallback onChanged;

  @override
  ConsumerState<_CompactPostCard> createState() => _CompactPostCardState();
}

class _CompactPostCardState extends ConsumerState<_CompactPostCard> {
  late bool _liked = widget.post.likedByMe;
  late int _likeCount = widget.post.likeCount;

  Future<void> _toggleLike() async {
    setState(() {
      _liked = !_liked;
      _likeCount += _liked ? 1 : -1;
    });
    final repo = ref.read(feedRepositoryProvider);
    try {
      final updated = _liked
          ? await repo.like(widget.post.id)
          : await repo.unlike(widget.post.id);
      if (mounted) {
        setState(() {
          _liked = updated.likedByMe;
          _likeCount = updated.likeCount;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _liked = !_liked;
          _likeCount += _liked ? 1 : -1;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: () => context.push('/posts/${p.id}'),
      child: Container(
        width: 214,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
          boxShadow: [
            BoxShadow(
              color: cs.shadow.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Author
            Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: cs.primaryContainer,
                  backgroundImage: p.author.avatarUrl != null
                      ? CachedNetworkImageProvider(p.author.avatarUrl!)
                      : null,
                  child: p.author.avatarUrl == null
                      ? Text(
                          p.author.username[0].toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            color: cs.onPrimaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    p.author.displayName ?? p.author.username,
                    style: tt.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Body or image
            Expanded(
              child: p.body != null && p.body!.isNotEmpty
                  ? Text(
                      p.body!,
                      style: tt.bodySmall?.copyWith(height: 1.4),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    )
                  : p.imageUrls.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImage(
                        imageUrl: p.imageUrls.first,
                        fit: BoxFit.cover,
                        width: double.infinity,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            // Bottom: anime tag + likes
            const SizedBox(height: 8),
            Row(
              children: [
                if (p.relatedAnime != null)
                  Expanded(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.movie_outlined, size: 11, color: cs.primary),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            p.relatedAnime!.displayTitle,
                            style: tt.labelSmall?.copyWith(color: cs.primary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  const Spacer(),
                GestureDetector(
                  onTap: _toggleLike,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _liked ? Icons.favorite : Icons.favorite_border,
                        size: 14,
                        color: _liked ? Colors.redAccent : cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '$_likeCount',
                        style: tt.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// â”€â”€â”€ Anime section (horizontal cards) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _AnimeSection extends StatelessWidget {
  const _AnimeSection({required this.section});
  final JikanDiscoverSection section;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              section.title,
              style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (section.subtitle != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
              child: Text(
                section.subtitle!,
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            )
          else
            const SizedBox(height: 8),
          SizedBox(
            height: 236,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: section.items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) => _AnimeCard(item: section.items[i]),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimeCard extends ConsumerWidget {
  const _AnimeCard({required this.item});
  final JikanDiscoverItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return SizedBox(
      width: 132,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => context.push('/anime/${item.malId}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                children: [
                  item.imageUrl == null
                      ? Container(
                          width: 132,
                          height: 186,
                          color: cs.surfaceContainerHigh,
                          child: const Icon(Icons.movie_outlined),
                        )
                      : CachedNetworkImage(
                          imageUrl: item.imageUrl!,
                          width: 132,
                          height: 186,
                          fit: BoxFit.cover,
                        ),
                  if (item.score != null)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 10,
                              color: Color(0xFFFFD700),
                            ),
                            const SizedBox(width: 2),
                            Text(
                              item.score!.toStringAsFixed(1),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tt.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
            if (item.year != null)
              Text(
                '${item.year}',
                maxLines: 1,
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
          ],
        ),
      ),
    );
  }
}

void refreshSocialTabs(WidgetRef ref) {
  ref.invalidate(_discoverProvider);
  ref.invalidate(_trendingProvider);
  ref.invalidate(_feedSuggestedProvider);
}
