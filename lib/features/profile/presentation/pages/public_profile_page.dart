import 'package:kizuna/features/safety.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/domain/models/user.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../collections/data/collection_repository.dart';
import '../../../collections/domain/models/collection.dart';
import '../../../tracking/data/tracking_repository.dart';
import '../../data/profile_repository.dart';
import '../../data/user_repository.dart';
import '../widgets/showcase_anime_section.dart';
import '../widgets/user_activity_section.dart';
import '../widgets/user_posts_section.dart';

final _publicProfileProvider = FutureProvider.autoDispose.family<User, String>((
  ref,
  username,
) {
  return ref.read(userRepositoryProvider).getProfile(username);
});

final _publicCollectionsProvider = FutureProvider.autoDispose
    .family<List<Collection>, String>((ref, username) async {
      final page = await ref
          .read(collectionRepositoryProvider)
          .listForUser(username);
      return page.items;
    });

final _isFollowingProvider = FutureProvider.autoDispose.family<bool, String>((
  ref,
  username,
) {
  return ref.read(userRepositoryProvider).isFollowing(username);
});

final _publicStatsProvider = FutureProvider.autoDispose
    .family<ProfileStats, String>((ref, username) {
      return ref.read(profileRepositoryProvider).userStats(username);
    });

final _mutualsProvider = FutureProvider.autoDispose.family<List<User>, String>((
  ref,
  username,
) {
  return ref.read(userRepositoryProvider).mutuals(username);
});

class PublicProfilePage extends ConsumerWidget {
  const PublicProfilePage({super.key, required this.username});

  final String username;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(_publicProfileProvider(username));
    return profileAsync.when(
      data: (user) => _ProfileView(user: user),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: Text('@$username')),
        body: Center(child: Text(e.toString())),
      ),
      loading: () => Scaffold(
        appBar: AppBar(title: Text('@$username')),
        body: const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Main profile view
// ---------------------------------------------------------------------------

class _ProfileView extends ConsumerWidget {
  const _ProfileView({required this.user});

  final User user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(_publicStatsProvider(user.username));
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(_publicProfileProvider(user.username));
          ref.invalidate(_publicStatsProvider(user.username));
          ref.invalidate(_isFollowingProvider(user.username));
        },
        child: CustomScrollView(
          slivers: [
            // ── Gradient banner SliverAppBar ──
            SliverAppBar(
              actions: [
                if (user.id !=
                    ref.watch(authControllerProvider).valueOrNull?.id)
                  UserSafetyMenu(user.id),
              ],
              expandedHeight: 160,
              pinned: true,
              stretch: true,
              backgroundColor: cs.primary,
              flexibleSpace: FlexibleSpaceBar(
                background: user.bannerUrl != null
                    ? CachedNetworkImage(
                        imageUrl: user.bannerUrl!,
                        fit: BoxFit.cover,
                        color: Colors.black.withValues(alpha: 0.2),
                        colorBlendMode: BlendMode.darken,
                        errorWidget: (_, __, ___) => _GradientBanner(cs: cs),
                      )
                    : _GradientBanner(cs: cs),
              ),
            ),

            // ── Body ──
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ─── Avatar row + Follow button ───
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Avatar with border
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: cs.surface, width: 4),
                            ),
                            child: CircleAvatar(
                              radius: 40,
                              backgroundColor: cs.surfaceContainerHighest,
                              backgroundImage: user.avatarUrl == null
                                  ? null
                                  : CachedNetworkImageProvider(user.avatarUrl!),
                              child: user.avatarUrl == null
                                  ? Text(
                                      user.username[0].toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 28,
                                        fontWeight: FontWeight.bold,
                                        color: cs.onSurfaceVariant,
                                      ),
                                    )
                                  : null,
                            ),
                          ),

                          const Spacer(),

                          // Follow / Unfollow pill button
                          _FollowButton(username: user.username),
                        ],
                      ),
                    ),
                  ),

                  // ─── Name, handle, bio ───
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  user.displayName ?? user.username,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (user.isVerified)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Icon(
                                    Icons.verified,
                                    color: cs.primary,
                                    size: 20,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '@${user.username}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          if (user.bio != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              user.bio!,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // ─── Follower facepile + social counts ───
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: statsAsync.when(
                        data: (s) =>
                            _FollowerRow(stats: s, username: user.username),
                        loading: () => const SizedBox.shrink(),
                        error: (_, __) => const SizedBox.shrink(),
                      ),
                    ),
                  ),

                  // ─── Stats 2×2 grid ───
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: statsAsync.when(
                      data: (s) =>
                          _StatsGrid(stats: s, username: user.username),
                      error: (e, _) => Text(e.toString()),
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                    ),
                  ),

                  // ─── Secondary pills row ───
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    child: statsAsync.when(
                      data: (s) => _SecondaryStatsPills(
                        stats: s,
                        username: user.username,
                      ),
                      loading: () => const SizedBox.shrink(),
                      error: (_, __) => const SizedBox.shrink(),
                    ),
                  ),

                  const Divider(height: 1),

                  // ─── Content sections ───
                  ShowcaseAnimeSection(user: user),
                  _WatchingNowSection(username: user.username),
                  _PublicCollections(username: user.username),
                  _MutualsSection(username: user.username),
                  UserPostsSection(username: user.username),
                  UserActivitySection(username: user.username),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Gradient Banner
// ---------------------------------------------------------------------------

class _GradientBanner extends StatelessWidget {
  const _GradientBanner({required this.cs});
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cs.primary, cs.tertiary],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Follower Row (facepile + counts)
// ---------------------------------------------------------------------------

class _FollowerRow extends StatelessWidget {
  const _FollowerRow({required this.stats, required this.username});
  final ProfileStats stats;
  final String username;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: () => context.push('/user/$username/followers?tab=0'),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 6,
        children: [
          // Facepile
          if (stats.followerAvatars.isNotEmpty) ...[
            SizedBox(
              width: stats.followerAvatars.length * 22.0 + 8,
              height: 28,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (int i = 0; i < stats.followerAvatars.length; i++)
                    Positioned(
                      left: i * 18.0,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: cs.surface, width: 2),
                        ),
                        child: CircleAvatar(
                          radius: 12,
                          backgroundImage: CachedNetworkImageProvider(
                            stats.followerAvatars[i],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 4),
          ],
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${stats.followerCount}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextSpan(
                  text: ' followers',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          GestureDetector(
            onTap: () => context.push('/user/$username/followers?tab=1'),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${stats.followingCount}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextSpan(
                    text: ' following',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2×2 Stats Grid (Watching, Completed, Planning, Paused)
// ---------------------------------------------------------------------------

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats, required this.username});
  final ProfileStats stats;
  final String username;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final cells = <(String, int, Color, String?)>[
      ('Watching', stats.watching, Colors.blue, '/user/$username/tracking'),
      ('Completed', stats.completed, Colors.green, '/user/$username/tracking'),
      ('Planning', stats.planning, Colors.orange, '/user/$username/tracking'),
      ('Paused', stats.paused, Colors.grey, '/user/$username/tracking'),
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisExtent: 36 + MediaQuery.textScalerOf(context).scale(48),
      padding: EdgeInsets.zero,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      children: [
        for (final (label, value, color, route) in cells)
          GestureDetector(
            onTap: route == null ? null : () => context.push(route),
            child: Container(
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: cs.outlineVariant.withValues(alpha: 0.3),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        label,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$value',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Secondary pills (Episodes, Posts, Dropped, Avg Score)
// ---------------------------------------------------------------------------

class _SecondaryStatsPills extends StatelessWidget {
  const _SecondaryStatsPills({required this.stats, required this.username});
  final ProfileStats stats;
  final String username;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    final pills = <(String, String, String?)>[
      ('Dropped', '${stats.dropped}', null),
      (
        'Avg Score',
        stats.averageScore == null
            ? '—'
            : stats.averageScore!.toStringAsFixed(1),
        null,
      ),
      ('Episodes', '${stats.totalEpisodesWatched}', null),
      ('Posts', '${stats.postCount}', '/user/$username/posts'),
    ];

    return Wrap(
      runSpacing: 8,
      children: [
        for (final (label, value, route) in pills)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: route == null ? null : () => context.push(route),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      value,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Follow / Unfollow button
// ---------------------------------------------------------------------------

class _FollowButton extends ConsumerStatefulWidget {
  const _FollowButton({required this.username});

  final String username;

  @override
  ConsumerState<_FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends ConsumerState<_FollowButton> {
  bool _busy = false;

  Future<void> _toggle(bool isFollowing) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(userRepositoryProvider);
      if (isFollowing) {
        await repo.unfollow(widget.username);
      } else {
        await repo.follow(widget.username);
      }
      ref.invalidate(_isFollowingProvider(widget.username));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Hide button if viewing own profile
    final me = ref.watch(authControllerProvider).valueOrNull;
    if (me != null && me.username == widget.username) {
      return const SizedBox.shrink();
    }

    final async = ref.watch(_isFollowingProvider(widget.username));
    return async.when(
      data: (isFollowing) => isFollowing
          ? OutlinedButton.icon(
              onPressed: _busy ? null : () => _toggle(true),
              icon: _busy
                  ? const _Spinner()
                  : const Icon(Icons.person_remove_outlined, size: 16),
              label: const Text('Unfollow'),
              style: OutlinedButton.styleFrom(
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          : FilledButton.icon(
              onPressed: _busy ? null : () => _toggle(false),
              icon: _busy
                  ? const _Spinner()
                  : const Icon(Icons.person_add_outlined, size: 16),
              label: const Text('Follow'),
              style: FilledButton.styleFrom(
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
      error: (_, __) => FilledButton.icon(
        onPressed: _busy
            ? null
            : () {
                // Retry the isFollowing check then toggle
                ref.invalidate(_isFollowingProvider(widget.username));
                _toggle(false);
              },
        icon: const Icon(Icons.person_add_outlined, size: 16),
        label: const Text('Follow'),
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      loading: () => const SizedBox(
        height: 36,
        width: 80,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Spinner helper
// ---------------------------------------------------------------------------

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 14,
    height: 14,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}

// ---------------------------------------------------------------------------
// Collections carousel
// ---------------------------------------------------------------------------

class _PublicCollections extends ConsumerWidget {
  const _PublicCollections({required this.username});

  final String username;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_publicCollectionsProvider(username));
    return async.when(
      data: (collections) {
        if (collections.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text(
                'Collections',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            SizedBox(
              height: 140,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: collections.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final c = collections[i];
                  return GestureDetector(
                    onTap: () => context.push('/collections/${c.id}'),
                    child: SizedBox(
                      width: 110,
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: c.coverImageUrl == null
                                  ? const ColoredBox(
                                      color: Color(0xFFE0E0E0),
                                      child: Center(
                                        child: Icon(
                                          Icons.collections_bookmark,
                                          size: 24,
                                        ),
                                      ),
                                    )
                                  : CachedNetworkImage(
                                      imageUrl: c.coverImageUrl!,
                                      fit: BoxFit.cover,
                                    ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    '${c.itemCount} items',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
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

// ---------------------------------------------------------------------------
// Mutuals section
// ---------------------------------------------------------------------------

class _MutualsSection extends ConsumerWidget {
  const _MutualsSection({required this.username});
  final String username;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_mutualsProvider(username));
    return async.when(
      data: (users) {
        if (users.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                'Mutuals',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            SizedBox(
              height: 84,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: users.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final u = users[i];
                  return GestureDetector(
                    onTap: () => context.push('/user/${u.username}'),
                    child: SizedBox(
                      width: 60,
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundImage: u.avatarUrl == null
                                ? null
                                : CachedNetworkImageProvider(u.avatarUrl!),
                            child: u.avatarUrl == null
                                ? Text(u.username[0].toUpperCase())
                                : null,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            u.displayName ?? u.username,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                            textAlign: TextAlign.center,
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

// ---------------------------------------------------------------------------
// Currently Watching section
// ---------------------------------------------------------------------------

class _WatchingNowSection extends ConsumerWidget {
  const _WatchingNowSection({required this.username});
  final String username;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(userWatchingProvider(username));
    return async.when(
      data: (entries) {
        if (entries.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                'Currently Watching',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            SizedBox(
              height: 140,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: entries.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final e = entries[i];
                  final cover = e.anime?.coverImageUrl;
                  return GestureDetector(
                    onTap: () => context.push('/anime/${e.anilistId}'),
                    child: SizedBox(
                      width: 80,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: cover == null
                                  ? const ColoredBox(
                                      color: Color(0xFFE0E0E0),
                                      child: Center(
                                        child: Icon(
                                          Icons.movie_outlined,
                                          size: 28,
                                        ),
                                      ),
                                    )
                                  : CachedNetworkImage(
                                      imageUrl: cover,
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            e.anime?.displayTitle ?? '—',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10),
                            textAlign: TextAlign.center,
                          ),
                          if (e.anime?.episodes != null)
                            Text(
                              'Ep ${e.progress}/${e.anime!.episodes}',
                              style: const TextStyle(
                                fontSize: 9,
                                color: Colors.grey,
                              ),
                              textAlign: TextAlign.center,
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
