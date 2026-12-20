import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/achievement_repository.dart';
import '../../domain/models/achievement.dart';

class AchievementsPage extends ConsumerWidget {
  const AchievementsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlockedAsync = ref.watch(myAchievementsProvider);
    final progressAsync = ref.watch(myAchievementProgressProvider);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          // ignore: unused_result
          ref.refresh(myAchievementsProvider.future);
          // ignore: unused_result
          ref.refresh(myAchievementProgressProvider.future);
        },
        child: CustomScrollView(
          slivers: [
            // ── Header ──
            SliverAppBar(
              expandedHeight: 140,
              pinned: true,
              stretch: true,
              flexibleSpace: FlexibleSpaceBar(
                title: const Text(
                  'Achievements',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.white),
                ),
                background: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFD4AF37),
                        Color(0xFFB8860B),
                      ],
                    ),
                  ),
                  child: const Center(
                    child: Icon(Icons.emoji_events,
                        size: 56, color: Colors.white38),
                  ),
                ),
              ),
            ),

            // ── Points + unlocked summary ──
            unlockedAsync.when(
              data: (items) {
                final totalPoints =
                    items.fold(0, (s, ua) => s + ua.achievement.points);
                final gold =
                    items.where((u) => u.achievement.tier == 'gold').length;
                final silver =
                    items.where((u) => u.achievement.tier == 'silver').length;
                final bronze =
                    items.where((u) => u.achievement.tier == 'bronze').length;

                return SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Row(
                      children: [
                        _SummaryChip(
                          icon: Icons.star,
                          label: '$totalPoints pts',
                          color: const Color(0xFFD4AF37),
                        ),
                        const SizedBox(width: 8),
                        _TierChip(
                            count: gold,
                            color: const Color(0xFFD4AF37),
                            label: 'Gold'),
                        const SizedBox(width: 8),
                        _TierChip(
                            count: silver,
                            color: const Color(0xFFB0B0B0),
                            label: 'Silver'),
                        const SizedBox(width: 8),
                        _TierChip(
                            count: bronze,
                            color: const Color(0xFFCD7F32),
                            label: 'Bronze'),
                      ],
                    ),
                  ),
                );
              },
              loading: () => const SliverToBoxAdapter(child: SizedBox.shrink()),
              error: (_, __) =>
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
            ),

            // ── In-progress section ──
            progressAsync.when(
              data: (progressList) {
                final inProgress = progressList
                    .where((p) => !p.awarded && p.progress > 0)
                    .toList();
                if (inProgress.isEmpty) {
                  return const SliverToBoxAdapter(child: SizedBox.shrink());
                }
                return SliverMainAxisGroup(slivers: [
                  const SliverToBoxAdapter(
                    child: _SectionHeader(
                        title: 'In Progress',
                        icon: Icons.trending_up,
                        color: Colors.blue),
                  ),
                  SliverList.separated(
                    itemCount: inProgress.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, indent: 72),
                    itemBuilder: (_, i) =>
                        _ProgressCard(progress: inProgress[i]),
                  ),
                ]);
              },
              loading: () => const SliverToBoxAdapter(child: SizedBox.shrink()),
              error: (_, __) =>
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
            ),

            // ── Unlocked section ──
            unlockedAsync.when(
              data: (items) {
                if (items.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(40),
                      child: Column(
                        children: [
                          Icon(Icons.emoji_events_outlined,
                              size: 64,
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant),
                          const SizedBox(height: 16),
                          Text(
                            'No achievements yet',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Keep watching, tracking, and engaging\nto earn your first badge!',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                // Group by tier
                final gold =
                    items.where((u) => u.achievement.tier == 'gold').toList();
                final silver =
                    items.where((u) => u.achievement.tier == 'silver').toList();
                final bronze = items
                    .where((u) => u.achievement.tier != 'gold' &&
                        u.achievement.tier != 'silver')
                    .toList();

                return SliverMainAxisGroup(slivers: [
                  if (gold.isNotEmpty) ...[
                    const SliverToBoxAdapter(
                      child: _SectionHeader(
                          title: 'Gold',
                          icon: Icons.emoji_events,
                          color: Color(0xFFD4AF37)),
                    ),
                    SliverList.separated(
                      itemCount: gold.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, indent: 72),
                      itemBuilder: (_, i) =>
                          _AchievementCard(userAchievement: gold[i]),
                    ),
                  ],
                  if (silver.isNotEmpty) ...[
                    const SliverToBoxAdapter(
                      child: _SectionHeader(
                          title: 'Silver',
                          icon: Icons.emoji_events,
                          color: Color(0xFFB0B0B0)),
                    ),
                    SliverList.separated(
                      itemCount: silver.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, indent: 72),
                      itemBuilder: (_, i) =>
                          _AchievementCard(userAchievement: silver[i]),
                    ),
                  ],
                  if (bronze.isNotEmpty) ...[
                    const SliverToBoxAdapter(
                      child: _SectionHeader(
                          title: 'Bronze',
                          icon: Icons.emoji_events,
                          color: Color(0xFFCD7F32)),
                    ),
                    SliverList.separated(
                      itemCount: bronze.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, indent: 72),
                      itemBuilder: (_, i) =>
                          _AchievementCard(userAchievement: bronze[i]),
                    ),
                  ],
                ]);
              },
              loading: () => const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => SliverFillRemaining(
                child: Center(child: Text(e.toString())),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Section Header
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(
      {required this.title, required this.icon, required this.color});
  final String title;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                  letterSpacing: 0.5,
                ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Summary chip
// ---------------------------------------------------------------------------

class _SummaryChip extends StatelessWidget {
  const _SummaryChip(
      {required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 12)),
        ],
      ),
    );
  }
}

class _TierChip extends StatelessWidget {
  const _TierChip(
      {required this.count, required this.color, required this.label});
  final int count;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$count $label',
        style: TextStyle(
            color: color, fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Unlocked achievement card
// ---------------------------------------------------------------------------

class _AchievementCard extends StatelessWidget {
  const _AchievementCard({required this.userAchievement});
  final UserAchievement userAchievement;

  Color _tierColor(String tier) => switch (tier) {
        'gold' => const Color(0xFFD4AF37),
        'silver' => const Color(0xFFB0B0B0),
        _ => const Color(0xFFCD7F32),
      };

  @override
  Widget build(BuildContext context) {
    final a = userAchievement.achievement;
    final color = _tierColor(a.tier);
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          // Badge circle
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  color.withValues(alpha: 0.8),
                  color.withValues(alpha: 0.3),
                ],
              ),
              border: Border.all(color: color, width: 2),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.3),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ],
            ),
            child:
                const Icon(Icons.emoji_events, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 16),

          // Text
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        a.name,
                        style: theme.textTheme.bodyLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '+${a.points}',
                        style: TextStyle(
                            color: color,
                            fontSize: 11,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  a.description,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 4),
                Text(
                  'Unlocked ${DateFormat.yMMMd().format(userAchievement.awardedAt.toLocal())}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w500,
                    fontSize: 11,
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

// ---------------------------------------------------------------------------
// In-progress achievement card with progress bar
// ---------------------------------------------------------------------------

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.progress});
  final AchievementProgress progress;

  Color _tierColor(String tier) => switch (tier) {
        'gold' => const Color(0xFFD4AF37),
        'silver' => const Color(0xFFB0B0B0),
        _ => const Color(0xFFCD7F32),
      };

  @override
  Widget build(BuildContext context) {
    final a = progress.achievement;
    final color = _tierColor(a.tier);
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final pct = (progress.progress * 100).clamp(0, 100).toInt();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          // Dimmed badge
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.12),
              border: Border.all(
                  color: color.withValues(alpha: 0.4), width: 2),
            ),
            child: Icon(Icons.emoji_events,
                color: color.withValues(alpha: 0.5), size: 24),
          ),
          const SizedBox(width: 16),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        a.name,
                        style: theme.textTheme.bodyLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$pct%',
                      style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.bold,
                          fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  a.description,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 6),
                // Progress bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress.progress.clamp(0.0, 1.0),
                    backgroundColor: color.withValues(alpha: 0.15),
                    valueColor: AlwaysStoppedAnimation(color),
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${progress.currentValue} / ${progress.targetValue}',
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
