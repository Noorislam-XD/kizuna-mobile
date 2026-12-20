import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/api/pagination.dart' as api;
import '../../../auth/domain/models/user.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/user_repository.dart';

final _userQueryProvider = StateProvider.autoDispose<String>((_) => '');

final _userSearchProvider =
    FutureProvider.autoDispose<api.Page<User>>((ref) async {
  final q = ref.watch(_userQueryProvider);
  if (q.trim().length < 2) {
    return const api.Page(items: [], total: 0, limit: 20, offset: 0);
  }
  return ref.read(userRepositoryProvider).search(q.trim());
});

/// People suggested by the backend, with public fallback when no followers exist.
final _suggestedUsersProvider =
    FutureProvider.autoDispose<List<User>>((ref) async {
  return ref.read(userRepositoryProvider).suggested();
});

final _isFollowingProvider =
    FutureProvider.autoDispose.family<bool, String>((ref, username) {
  return ref.read(userRepositoryProvider).isFollowing(username);
});

class UserSearchPage extends ConsumerStatefulWidget {
  const UserSearchPage({super.key});

  @override
  ConsumerState<UserSearchPage> createState() => _UserSearchPageState();
}

class _UserSearchPageState extends ConsumerState<UserSearchPage> {
  final _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(_userQueryProvider.notifier).state = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(_userSearchProvider);
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          onChanged: _onChanged,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Search users…',
            border: InputBorder.none,
          ),
        ),
        actions: [
          if (_controller.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _controller.clear();
                ref.read(_userQueryProvider.notifier).state = '';
              },
            ),
        ],
      ),
      body: results.when(
        data: (page) {
          final q = ref.watch(_userQueryProvider);
          if (q.trim().length < 2) {
            return const _FollowSuggestions();
          }
          if (page.items.isEmpty) {
            return const Center(child: Text('No users found.'));
          }
          return ListView.separated(
            itemCount: page.items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) => _UserTile(user: page.items[i]),
          );
        },
        error: (e, _) => Center(child: Text(e.toString())),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Follow suggestions — shown when the search field is empty
// ---------------------------------------------------------------------------

class _FollowSuggestions extends ConsumerWidget {
  const _FollowSuggestions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_suggestedUsersProvider);
    return async.when(
      data: (users) {
        if (users.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Search for users by username or display name.\nNew people will appear here as the community grows.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'People to discover',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: users.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) => _UserTile(user: users[i]),
              ),
            ),
          ],
        );
      },
      error: (_, __) => const Center(child: Text('Type to search users.')),
      loading: () => const Center(child: CircularProgressIndicator()),
    );
  }
}

// ---------------------------------------------------------------------------
// User tile — shared between search results and suggestions
// ---------------------------------------------------------------------------

class _UserTile extends ConsumerWidget {
  const _UserTile({required this.user});

  final User user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(authControllerProvider).valueOrNull;
    final isMe = me?.username == user.username;
    return ListTile(
      leading: CircleAvatar(
        backgroundImage: user.avatarUrl == null
            ? null
            : CachedNetworkImageProvider(user.avatarUrl!),
        child: user.avatarUrl == null
            ? Text(user.username[0].toUpperCase())
            : null,
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(user.displayName ?? user.username,
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          if (user.isVerified)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Icon(Icons.verified, color: Colors.blue, size: 14),
            ),
        ],
      ),
      subtitle: Text('@${user.username}'),
      trailing: isMe ? null : _FollowAction(username: user.username),
      onTap: () => context.push('/user/${user.username}'),
    );
  }
}

class _FollowAction extends ConsumerStatefulWidget {
  const _FollowAction({required this.username});

  final String username;

  @override
  ConsumerState<_FollowAction> createState() => _FollowActionState();
}

class _FollowActionState extends ConsumerState<_FollowAction> {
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
      ref.invalidate(_suggestedUsersProvider);
      ref.invalidate(_isFollowingProvider(widget.username));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_isFollowingProvider(widget.username));
    return async.when(
      data: (isFollowing) => OutlinedButton(
        onPressed: _busy ? null : () => _toggle(isFollowing),
        child: _busy
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(isFollowing ? 'Unfollow' : 'Follow'),
      ),
      error: (_, __) => const SizedBox.shrink(),
      loading: () => const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    );
  }
}
