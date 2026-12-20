import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/user_repository.dart';
import '../../../auth/domain/models/user.dart';

final _followersProvider =
    FutureProvider.autoDispose.family<List<User>, String>((ref, username) {
  return ref.read(userRepositoryProvider).followers(username);
});

final _followingProvider =
    FutureProvider.autoDispose.family<List<User>, String>((ref, username) {
  return ref.read(userRepositoryProvider).following(username);
});

/// Tabbed page showing [username]'s followers and following lists.
class FollowersPage extends ConsumerStatefulWidget {
  const FollowersPage({
    super.key,
    required this.username,
    this.initialTab = 0,
  });

  final String username;
  final int initialTab;

  @override
  ConsumerState<FollowersPage> createState() => _FollowersPageState();
}

class _FollowersPageState extends ConsumerState<FollowersPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab =
        TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('@${widget.username}'),
        bottom: TabBar(
          controller: _tab,
          tabs: const [Tab(text: 'Followers'), Tab(text: 'Following')],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          _UserList(provider: _followersProvider(widget.username)),
          _UserList(provider: _followingProvider(widget.username)),
        ],
      ),
    );
  }
}

class _UserList extends ConsumerWidget {
  const _UserList({required this.provider});

  final ProviderListenable<AsyncValue<List<User>>> provider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(provider);
    return async.when(
      data: (users) {
        if (users.isEmpty) {
          return const Center(child: Text('Nobody here yet.'));
        }
        return ListView.separated(
          itemCount: users.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, i) {
            final u = users[i];
            return ListTile(
              leading: CircleAvatar(
                backgroundImage:
                    u.avatarUrl == null ? null : NetworkImage(u.avatarUrl!),
                child: u.avatarUrl == null
                    ? Text(u.username[0].toUpperCase())
                    : null,
              ),
              title: Text(u.displayName ?? u.username),
              subtitle: Text('@${u.username}'),
              onTap: () => context.push('/user/${u.username}'),
            );
          },
        );
      },
      error: (e, _) => Center(child: Text(e.toString())),
      loading: () => const Center(child: CircularProgressIndicator()),
    );
  }
}
