import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/feed_repository.dart';
import '../../domain/models/post.dart';
import '../widgets/post_card.dart';

final _userAllPostsProvider = FutureProvider.autoDispose
    .family<List<Post>, String>((ref, username) async {
  final page =
      await ref.read(feedRepositoryProvider).byUser(username, limit: 50);
  return page.items;
});

/// Full paginated list of posts by a user — accessible from the public profile's
/// "See all" posts link.
class UserPostsPage extends ConsumerWidget {
  const UserPostsPage({super.key, required this.username});

  final String username;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_userAllPostsProvider(username));
    return Scaffold(
      appBar: AppBar(title: Text('@$username\'s posts')),
      body: async.when(
        data: (posts) {
          if (posts.isEmpty) {
            return const Center(child: Text('No posts yet.'));
          }
          return ListView.separated(
            itemCount: posts.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) => PostCard(
              post: posts[i],
              onChanged: () =>
                  ref.refresh(_userAllPostsProvider(username).future),
            ),
          );
        },
        error: (e, _) => Center(child: Text(e.toString())),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}
