import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../feed/data/feed_repository.dart';
import '../../../feed/domain/models/post.dart';

final _userPostsProvider =
    FutureProvider.autoDispose.family<List<Post>, String>((ref, username) async {
  final page =
      await ref.read(feedRepositoryProvider).byUser(username, limit: 5);
  return page.items;
});

/// Shows a compact list of the most recent posts by [username].
/// Intended for embedding in [PublicProfilePage].
class UserPostsSection extends ConsumerWidget {
  const UserPostsSection({super.key, required this.username});

  final String username;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_userPostsProvider(username));
    return async.when(
      data: (posts) {
        if (posts.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  Text('Posts',
                      style: Theme.of(context).textTheme.titleMedium),
                  const Spacer(),
                  TextButton(
                    onPressed: () => context
                        .push('/user/$username/posts'),
                    child: const Text('See all'),
                  ),
                ],
              ),
            ),
            for (final p in posts)
              ListTile(
                dense: true,
                title: p.body == null
                    ? const Text('(image post)',
                        style: TextStyle(fontStyle: FontStyle.italic))
                    : Text(p.body!,
                        maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.favorite_outline, size: 14),
                    const SizedBox(width: 2),
                    Text('${p.likeCount}',
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(width: 8),
                    const Icon(Icons.comment_outlined, size: 14),
                    const SizedBox(width: 2),
                    Text('${p.commentCount}',
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
                onTap: () => context.push('/posts/${p.id}'),
              ),
          ],
        );
      },
      error: (_, __) => const SizedBox.shrink(),
      loading: () => const SizedBox.shrink(),
    );
  }
}
