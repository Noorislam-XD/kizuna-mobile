import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../activity/data/activity_repository.dart';
import '../../../activity/domain/models/activity_event.dart';

/// Shows a capped list of a user's recent tracking activity — intended for
/// embedding in `PublicProfilePage`.
class UserActivitySection extends ConsumerWidget {
  const UserActivitySection({super.key, required this.username});

  final String username;

  IconData _icon(ActivityEventType t) => switch (t) {
        ActivityEventType.statusChanged => Icons.swap_horiz,
        ActivityEventType.progressUpdated => Icons.play_circle_outline,
        ActivityEventType.scoreSet => Icons.star_outline,
        ActivityEventType.unknown => Icons.circle_outlined,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(userActivityProvider(username));
    return async.when(
      data: (events) {
        if (events.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(
                'Recent Activity',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final e in events)
              ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor:
                      Theme.of(context).colorScheme.secondaryContainer,
                  child: Icon(
                    _icon(e.eventType),
                    size: 14,
                    color: Theme.of(context).colorScheme.onSecondaryContainer,
                  ),
                ),
                title: Text(e.summary,
                    maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13)),
                trailing: Text(
                  DateFormat.MMMd().format(e.createdAt.toLocal()),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        );
      },
      error: (_, __) => const SizedBox.shrink(),
      loading: () => const SizedBox.shrink(),
    );
  }
}
