import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kizuna/features/profile/data/profile_repository.dart';
import 'package:kizuna/features/subscription/presentation/widgets/plus_gate_widget.dart';

class AdvancedStatsPage extends ConsumerWidget {
  const AdvancedStatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PlusGateWidget(
      featureName: 'Advanced Stats',
      description:
          'Deep-dive into your anime and manga consumption trends, score distribution, and activity timeline.',
      child: Scaffold(
        appBar: AppBar(
          title: const Row(
            children: [
              Icon(Icons.bar_chart_rounded),
              SizedBox(width: 8),
              Text('Advanced Stats'),
            ],
          ),
        ),
        body: const _AdvancedStatsBody(),
      ),
    );
  }
}

class _AdvancedStatsBody extends ConsumerWidget {
  const _AdvancedStatsBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(myStatsProvider);
    return statsAsync.when(
      data: (stats) => RefreshIndicator(
        onRefresh: () async => ref.refresh(myStatsProvider.future),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _SectionHeader(title: 'Library Overview'),
            const SizedBox(height: 12),
            _StatusBreakdownChart(stats: stats),
            const SizedBox(height: 24),
            const _SectionHeader(title: 'Scores & Episodes'),
            const SizedBox(height: 12),
            _ScoreEpisodesGrid(stats: stats),
            const SizedBox(height: 24),
            const _SectionHeader(title: 'Social'),
            const SizedBox(height: 12),
            _SocialGrid(stats: stats),
            const SizedBox(height: 32),
          ],
        ),
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(e.toString(), textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

// ─── Status Breakdown Chart ───────────────────────────────────────────────────

class _StatusBreakdownChart extends StatelessWidget {
  const _StatusBreakdownChart({required this.stats});
  final ProfileStats stats;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = stats.watching +
        stats.completed +
        stats.planning +
        stats.paused +
        stats.dropped;

    final rows = [
      ('Watching', stats.watching, Colors.blue),
      ('Completed', stats.completed, Colors.green),
      ('Planning', stats.planning, Colors.orange),
      ('Paused', stats.paused, Colors.grey),
      ('Dropped', stats.dropped, Colors.red),
    ];

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Stacked bar
          if (total > 0) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Row(
                children: rows.map((r) {
                  final (_, count, color) = r;
                  final pct = count / total;
                  return Flexible(
                    flex: (pct * 1000).round().clamp(1, 1000),
                    child: Container(height: 16, color: color),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
          ],
          // Legend
          Wrap(
            spacing: 16,
            runSpacing: 10,
            children: rows.map((r) {
              final (label, count, color) = r;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                      width: 10, height: 10,
                      decoration: BoxDecoration(
                          color: color, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text(label,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  const SizedBox(width: 4),
                  Text('$count',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(fontWeight: FontWeight.bold)),
                ],
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Text(
            'Total: $total entries',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

// ─── Score & Episodes Grid ────────────────────────────────────────────────────

class _ScoreEpisodesGrid extends StatelessWidget {
  const _ScoreEpisodesGrid({required this.stats});
  final ProfileStats stats;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Average Score', stats.averageScore == null
          ? '—'
          : stats.averageScore!.toStringAsFixed(2), Icons.star_half_outlined, Colors.amber),
      ('Episodes Watched', '${stats.totalEpisodesWatched}',
          Icons.play_circle_outline, Colors.blue),
      ('Posts', '${stats.postCount}', Icons.article_outlined, Colors.teal),
      ('Achievements', '${stats.achievementCount}',
          Icons.emoji_events_outlined, Colors.orange),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.6,
      children: items.map((item) {
        final (label, value, icon, color) = item;
        return _StatCard(label: label, value: value, icon: icon, color: color);
      }).toList(),
    );
  }
}

// ─── Social Grid ─────────────────────────────────────────────────────────────

class _SocialGrid extends StatelessWidget {
  const _SocialGrid({required this.stats});
  final ProfileStats stats;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Followers', '${stats.followerCount}', Icons.people_outline, Colors.purple),
      ('Following', '${stats.followingCount}', Icons.person_add_outlined, Colors.indigo),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.6,
      children: items.map((item) {
        final (label, value, icon, color) = item;
        return _StatCard(label: label, value: value, icon: icon, color: color);
      }).toList(),
    );
  }
}

// ─── Reusable Stat Card ───────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

// ─── Section Header ───────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
    );
  }
}
