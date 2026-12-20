import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/subscription_repository.dart';

/// A reusable gating widget for Kizuna Plus features.
///
/// When the user is on a free tier, renders a locked overlay with an
/// "Upgrade" CTA instead of [child]. When the user is Plus, renders [child]
/// normally.
///
/// Example:
/// ```dart
/// PlusGateWidget(
///   featureName: 'AI Recommendations',
///   child: const RecommendationsList(),
/// )
/// ```
class PlusGateWidget extends ConsumerWidget {
  const PlusGateWidget({
    super.key,
    required this.child,
    required this.featureName,
    this.description,
  });

  final Widget child;
  final String featureName;
  final String? description;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subAsync = ref.watch(mySubscriptionProvider);

    return subAsync.when(
      data: (sub) {
        if (sub.isActive && sub.tier == 'plus') return child;
        return _PlusLockedView(
            featureName: featureName, description: description);
      },
      // While loading, optimistically show content
      loading: () => child,
      // On error (e.g. free user with no subscription row) show gate
      error: (_, __) => _PlusLockedView(
          featureName: featureName, description: description),
    );
  }
}

class _PlusLockedView extends StatelessWidget {
  const _PlusLockedView({required this.featureName, this.description});
  final String featureName;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [cs.primary.withValues(alpha: 0.15), cs.tertiary.withValues(alpha: 0.1)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.workspace_premium,
                  size: 48, color: cs.primary),
            ),
            const SizedBox(height: 20),
            Text(
              'Kizuna Plus',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
                color: cs.primary,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$featureName is a Plus-exclusive feature.',
              style: theme.textTheme.bodyLarge
                  ?.copyWith(fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            if (description != null) ...[
              const SizedBox(height: 8),
              Text(
                description!,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: cs.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 28),
            if (const bool.fromEnvironment('FREE_BETA', defaultValue: true))
              const Text('Plus will be available after the free beta.')
            else ...[
            FilledButton.icon(
              onPressed: () => context.push('/paywall'),
              icon: const Icon(Icons.star_outline),
              label: const Text('Upgrade to Plus'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                    horizontal: 28, vertical: 14),
                shape: const StadiumBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '\$4.99 / month Â· Cancel anytime',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: cs.onSurfaceVariant),
            ),
            ],
          ],
        ),
      ),
    );
  }
}
