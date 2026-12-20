import 'package:kizuna/features/safety.dart';
import '../../../hub/play.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_provider.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../notifications/data/notification_repository.dart';
import '../../data/profile_repository.dart';
import '../../data/user_repository.dart';
import '../widgets/edit_profile_sheet.dart';
import 'package:kizuna/features/subscription/presentation/widgets/premium_badge.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final stats = ref.watch(myStatsProvider);
    final player =
        ref.watch(playOverrideProvider) ?? ref.watch(playProvider).valueOrNull;
    final equipped = player?['equipped'] as Map? ?? {};
    final frame = equipped['frame'];
    final nameColor = equipped['name'];
    final backdrop = equipped['background'];
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(authControllerProvider.notifier).refresh();
          ref.invalidate(myStatsProvider);
          await ref.read(myStatsProvider.future);
        },
        child: CustomScrollView(
          slivers: [
            // ── Custom SliverAppBar with banner ──
            SliverAppBar(
              expandedHeight: 160,
              pinned: true,
              stretch: true,
              backgroundColor: cs.primary,
              flexibleSpace: FlexibleSpaceBar(
                background: backdrop != null || user.bannerUrl == null
                    ? Image.asset(
                        'assets/art/${backdrop ?? "harbor"}.png',
                        fit: BoxFit.cover,
                        cacheWidth: 1080,
                        color: Colors.black26,
                        colorBlendMode: BlendMode.darken,
                      )
                    : user.bannerUrl != null
                    ? CachedNetworkImage(
                        imageUrl: user.bannerUrl!,
                        fit: BoxFit.cover,
                        color: Colors.black.withValues(alpha: 0.2),
                        colorBlendMode: BlendMode.darken,
                        errorWidget: (_, __, ___) => _GradientBanner(cs: cs),
                      )
                    : _GradientBanner(cs: cs),
              ),
              actions: [
                const _NotificationBell(),
                _ThemeToggleButton(),
                IconButton(
                  tooltip: 'Sign out',
                  icon: const Icon(Icons.logout, color: Colors.white),
                  onPressed: () =>
                      ref.read(authControllerProvider.notifier).logout(),
                ),
              ],
            ),

            // ── Body ──
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ─── Avatar row with Edit Profile pill ───
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Avatar with edit badge
                          Stack(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: frame == null
                                        ? cs.surface
                                        : rewardColor(frame, context),
                                    width: 4,
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 40,
                                  backgroundColor: cs.surfaceContainerHighest,
                                  backgroundImage: user.avatarUrl == null
                                      ? null
                                      : CachedNetworkImageProvider(
                                          user.avatarUrl!,
                                        ),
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
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: GestureDetector(
                                  onTap: () => showEditProfileSheet(context),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: cs.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: cs.surface,
                                        width: 2,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.edit,
                                      size: 14,
                                      color: cs.onPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const Spacer(),

                          // Edit Profile pill
                          OutlinedButton.icon(
                            onPressed: () => showEditProfileSheet(context),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Edit Profile'),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: cs.outline),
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
                                    color: nameColor == null
                                        ? null
                                        : rewardColor(nameColor, context),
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
                              if (user.isPremium) const PremiumBadge(),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '@${user.username}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: nameColor == null
                                  ? cs.onSurfaceVariant
                                  : rewardColor(nameColor, context),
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
                      child: stats.when(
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
                    child: stats.when(
                      data: (s) => _StatsGrid(stats: s),
                      error: (e, _) => Text(e.toString()),
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                    ),
                  ),

                  // ─── Secondary pill row ───
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    child: stats.when(
                      data: (s) => _SecondaryStatsPills(stats: s),
                      loading: () => const SizedBox.shrink(),
                      error: (_, __) => const SizedBox.shrink(),
                    ),
                  ),

                  const ProfileRewards(),
                  // ─── Menu Section ───
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Library',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: cs.onSurfaceVariant,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _MenuItem(
                    icon: Icons.bar_chart_rounded,
                    iconColor: Colors.deepPurple,
                    title: 'Advanced Stats',
                    subtitle: 'In-depth insights into your library trends',
                    onTap: () => context.push('/profile/advanced-stats'),
                  ),
                  _MenuItem(
                    icon: Icons.auto_awesome_outlined,
                    iconColor: Colors.amber,
                    title: 'Showcase Anime',
                    subtitle: 'Pin up to 8 anime on your public profile',
                    onTap: () => context.push('/profile/showcase'),
                  ),
                  _MenuItem(
                    icon: Icons.collections_bookmark_outlined,
                    iconColor: Colors.blue,
                    title: 'My Collections',
                    subtitle: 'Organize anime into custom lists',
                    onTap: () => context.push('/collections'),
                  ),
                  _MenuItem(
                    icon: Icons.emoji_events_outlined,
                    iconColor: Colors.orange,
                    title: 'Achievements',
                    subtitle: 'Milestones and badges you\'ve earned',
                    onTap: () => context.go('/profile/achievements'),
                  ),
                  _MenuItem(
                    icon: Icons.bookmark_border,
                    iconColor: Colors.purple,
                    title: 'Saved Posts',
                    subtitle: 'Posts you\'ve bookmarked for later',
                    onTap: () => context.push('/bookmarks'),
                  ),
                  _MenuItem(
                    icon: Icons.history,
                    iconColor: Colors.teal,
                    title: 'Activity',
                    subtitle: 'Your recent tracking and social activity',
                    onTap: () => context.go('/profile/activity'),
                  ),

                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Settings',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: cs.onSurfaceVariant,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _MenuItem(
                    icon: Icons.workspace_premium_outlined,
                    iconColor: const Color(0xFFA78BFA),
                    title: 'Kizuna Plus',
                    subtitle: user.isPremium
                        ? 'Plus member'
                        : 'Free beta · View membership details',
                    onTap: () => context.push('/paywall'),
                  ),
                  _MenuItem(
                    icon: Icons.shield_outlined,
                    iconColor: Colors.teal,
                    title: 'Safety',
                    subtitle: 'Privacy, community rules and blocked accounts',
                    onTap: () =>
                        Navigator.of(context, rootNavigator: true).push(
                          MaterialPageRoute(builder: (_) => const SafetyPage()),
                        ),
                  ),
                  _MenuItem(
                    icon: Icons.lock_outline,
                    iconColor: Colors.red,
                    title: 'Change Password',
                    subtitle: 'Update your account password',
                    onTap: () => context.push('/settings/password'),
                  ),

                  _MenuItem(
                    icon: Icons.manage_accounts_outlined,
                    iconColor: cs.primary,
                    title: 'Account settings',
                    subtitle: 'Manage your account and data',
                    onTap: () =>
                        Navigator.of(context, rootNavigator: true).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const _AccountSettings(),
                          ),
                        ),
                  ),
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
// Theme Toggle Button
// ---------------------------------------------------------------------------

class _ThemeToggleButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final brightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final isDark =
        mode == ThemeMode.dark ||
        (mode == ThemeMode.system && brightness == Brightness.dark);

    return IconButton(
      tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, animation) =>
            RotationTransition(turns: animation, child: child),
        child: Icon(
          isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          key: ValueKey(isDark),
          color: Colors.white,
        ),
      ),
      onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
    );
  }
}

// ---------------------------------------------------------------------------
// Notification bell with unread badge
// ---------------------------------------------------------------------------

class _NotificationBell extends ConsumerWidget {
  const _NotificationBell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final countAsync = ref.watch(unreadCountProvider);
    final count = countAsync.valueOrNull ?? 0;
    return IconButton(
      tooltip: 'Notifications',
      onPressed: () => context.push('/notifications'),
      icon: Badge.count(
        count: count,
        isLabelVisible: count > 0,
        child: const Icon(Icons.notifications_outlined, color: Colors.white),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Follower Row (facepile + follower/following counts)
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
  const _StatsGrid({required this.stats});
  final ProfileStats stats;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final cells = <(String, int, Color, String?)>[
      ('Watching', stats.watching, Colors.blue, '/anime-list/watching'),
      ('Completed', stats.completed, Colors.green, '/anime-list/completed'),
      ('Planning', stats.planning, Colors.orange, '/anime-list/planning'),
      ('Paused', stats.paused, Colors.grey, '/anime-list/paused'),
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
// Secondary stats pills (Dropped, Avg Score, Episodes, Posts)
// ---------------------------------------------------------------------------

class _SecondaryStatsPills extends StatelessWidget {
  const _SecondaryStatsPills({required this.stats});
  final ProfileStats stats;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    final pills = <(String, String)>[
      ('Dropped', '${stats.dropped}'),
      (
        'Avg Score',
        stats.averageScore == null
            ? '—'
            : stats.averageScore!.toStringAsFixed(1),
      ),
      ('Episodes', '${stats.totalEpisodesWatched}'),
      ('Posts', '${stats.postCount}'),
    ];

    return Wrap(
      runSpacing: 8,
      children: [
        for (final (label, value) in pills)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Styled menu item with color-coded icon and subtitle
// ---------------------------------------------------------------------------

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: cs.surfaceContainerHighest.withValues(alpha: 0.3),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 20, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountSettings extends ConsumerWidget {
  const _AccountSettings();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Account settings')),
      body: SafeArea(
        child: ListView(
          children: [
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('Change Password'),
              onTap: () => context.push('/settings/password'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.delete_forever_outlined),
              title: const Text('Delete Account'),
              subtitle: const Text('Permanently remove your account and data.'),
              textColor: Theme.of(context).colorScheme.error,
              onTap: () async {
                final password = await promptSafety(
                  context,
                  'Delete account permanently?',
                  'This removes your account and posts forever. Cancel any Play subscription separately. Enter your password to confirm.',
                  'Delete forever',
                  secret: true,
                );
                if (password != null && context.mounted) {
                  try {
                    await ref
                        .read(userRepositoryProvider)
                        .deleteAccount(password);
                    if (context.mounted) {
                      await ref.read(authControllerProvider.notifier).logout();
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text('Error: $e')));
                    }
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
