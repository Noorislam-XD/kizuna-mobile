import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'bulletins_page.dart';
import '../../data/notification_repository.dart';
import '../../domain/models/notification.dart';

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(notificationsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Updates and announcements',
            icon: const Icon(Icons.campaign_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const BulletinsPage()),
            ),
          ),
          TextButton(
            onPressed: () async {
              await ref.read(notificationRepositoryProvider).markAllRead();
              ref.invalidate(notificationsProvider);
              ref.invalidate(unreadCountProvider);
            },
            child: const Text('Mark all read'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(notificationsProvider);
          ref.invalidate(unreadCountProvider);
        },
        child: async.when(
          data: (items) {
            if (items.isEmpty) {
              return const Center(child: Text('No notifications yet.'));
            }
            return ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) => _NotificationTile(
                notification: items[i],
                onRead: () async {
                  if (!items[i].isRead) {
                    await ref
                        .read(notificationRepositoryProvider)
                        .markRead(items[i].id);
                    if (!context.mounted) return;
                    ref.invalidate(notificationsProvider);
                    ref.invalidate(unreadCountProvider);
                  }
                  if (!context.mounted) return;
                  _navigate(context, items[i]);
                },
              ),
            );
          },
          error: (e, _) => Center(child: Text(e.toString())),
          loading: () => const Center(child: CircularProgressIndicator()),
        ),
      ),
    );
  }

  void _navigate(BuildContext context, AppNotification n) {
    switch (n.kind) {
      case 'follow':
        if (n.actor != null) {
          context.push('/user/${n.actor!.username}');
        }
      case 'like':
      case 'comment':
        if (n.entityId != null) {
          context.push('/posts/${n.entityId}');
        }
      case 'achievement':
        context.push('/profile/achievements');
      default:
        break;
    }
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.onRead,
  });

  final AppNotification notification;
  final VoidCallback onRead;

  IconData _iconFor(String kind) {
    return switch (kind) {
      'follow' => Icons.person_add_outlined,
      'like' => Icons.favorite_border,
      'comment' => Icons.mode_comment_outlined,
      'achievement' => Icons.emoji_events_outlined,
      _ => Icons.notifications_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final unread = !n.isRead;
    return InkWell(
      onTap: onRead,
      child: Container(
        color: unread
            ? Theme.of(context)
                .colorScheme
                .primaryContainer
                .withValues(alpha: 0.15)
            : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            n.actor?.avatarUrl != null
                ? CircleAvatar(
                    radius: 20,
                    backgroundImage: NetworkImage(n.actor!.avatarUrl!),
                  )
                : CircleAvatar(
                    radius: 20,
                    child: Icon(_iconFor(n.kind)),
                  ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.message,
                    style: TextStyle(
                      fontWeight: unread ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat.yMMMd().add_jm().format(n.createdAt.toLocal()),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (unread)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Icon(Icons.circle, size: 8, color: Colors.blue),
              ),
          ],
        ),
      ),
    );
  }
}
