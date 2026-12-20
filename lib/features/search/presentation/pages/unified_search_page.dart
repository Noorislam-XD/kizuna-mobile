import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../anime/data/anime_repository.dart';
import '../../../anime/domain/models/anime.dart';
import '../../../feed/data/feed_repository.dart';
import '../../../feed/domain/models/post.dart';
import '../../../profile/data/user_repository.dart';
import '../../../auth/domain/models/user.dart';

// ─── Providers ─────────────────────────────────────────────────────────────

final _unifiedAnimeProvider =
    FutureProvider.autoDispose.family<List<AnimeSummary>, String>((ref, q) async {
  if (q.trim().isEmpty) return [];
  final results = await ref.read(animeRepositoryProvider).search(q);
  return results.items.take(20).toList();
});

final _unifiedUsersProvider =
    FutureProvider.autoDispose.family<List<User>, String>((ref, q) async {
  if (q.trim().isEmpty) return [];
  final page = await ref.read(userRepositoryProvider).search(q);
  return page.items;
});

final _unifiedPostsProvider =
    FutureProvider.autoDispose.family<List<Post>, String>((ref, q) async {
  if (q.trim().isEmpty) return [];
  return ref.read(feedRepositoryProvider).searchPosts(q);
});

// ─── Page ───────────────────────────────────────────────────────────────────

class UnifiedSearchPage extends ConsumerStatefulWidget {
  const UnifiedSearchPage({super.key, this.initialQuery, this.initialGenre});
  final String? initialQuery;
  final String? initialGenre;

  @override
  ConsumerState<UnifiedSearchPage> createState() => _UnifiedSearchPageState();
}

class _UnifiedSearchPageState extends ConsumerState<UnifiedSearchPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  late final TextEditingController _search =
      TextEditingController(text: widget.initialQuery ?? widget.initialGenre ?? '');
  String _query = '';

  @override
  void initState() {
    super.initState();
    if (_search.text.isNotEmpty) {
      _query = _search.text;
    }
    _search.addListener(() {
      final q = _search.text.trim();
      if (q != _query) setState(() => _query = q);
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _search,
          autofocus: widget.initialQuery == null,
          decoration: InputDecoration(
            hintText: 'Search anime, users, posts…',
            border: InputBorder.none,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _search.clear();
                      setState(() => _query = '');
                    },
                  )
                : null,
          ),
          textInputAction: TextInputAction.search,
        ),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Anime'),
            Tab(text: 'Users'),
            Tab(text: 'Posts'),
          ],
          indicatorColor: cs.primary,
          labelColor: cs.primary,
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _AnimeTab(query: _query),
          _UsersTab(query: _query),
          _PostsTab(query: _query),
        ],
      ),
    );
  }
}

// ─── Anime tab ──────────────────────────────────────────────────────────────

class _AnimeTab extends ConsumerWidget {
  const _AnimeTab({required this.query});
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (query.isEmpty) {
      return const _EmptyPrompt(label: 'Search for anime by title');
    }
    final async = ref.watch(_unifiedAnimeProvider(query));
    return async.when(
      data: (list) {
        if (list.isEmpty) return const _EmptyPrompt(label: 'No anime found');
        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            childAspectRatio: 0.58,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: list.length,
          itemBuilder: (_, i) {
            final a = list[i];
            return GestureDetector(
              onTap: () => context.push('/anime/${a.anilistId}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: a.coverImageUrl != null
                          ? CachedNetworkImage(
                              imageUrl: a.coverImageUrl!,
                              fit: BoxFit.cover,
                              width: double.infinity,
                            )
                          : const ColoredBox(
                              color: Color(0xFFE0E0E0),
                              child: Center(
                                  child: Icon(Icons.movie_outlined))),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    a.displayTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, height: 1.2),
                  ),
                ],
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _EmptyPrompt(label: e.toString()),
    );
  }
}

// ─── Users tab ──────────────────────────────────────────────────────────────

class _UsersTab extends ConsumerWidget {
  const _UsersTab({required this.query});
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (query.isEmpty) {
      return const _EmptyPrompt(label: 'Search for users by username');
    }
    final async = ref.watch(_unifiedUsersProvider(query));
    return async.when(
      data: (users) {
        if (users.isEmpty) return const _EmptyPrompt(label: 'No users found');
        return ListView.separated(
          itemCount: users.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, i) {
            final u = users[i];
            return ListTile(
              leading: CircleAvatar(
                backgroundImage: u.avatarUrl != null
                    ? CachedNetworkImageProvider(u.avatarUrl!)
                    : null,
                child: u.avatarUrl == null
                    ? Text(u.username[0].toUpperCase())
                    : null,
              ),
              title: Text(u.displayName ?? u.username,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('@${u.username}'),
              onTap: () => context.push('/user/${u.username}'),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _EmptyPrompt(label: e.toString()),
    );
  }
}

// ─── Posts tab ──────────────────────────────────────────────────────────────

class _PostsTab extends ConsumerWidget {
  const _PostsTab({required this.query});
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (query.isEmpty) {
      return const _EmptyPrompt(label: 'Search through community posts');
    }
    final async = ref.watch(_unifiedPostsProvider(query));
    return async.when(
      data: (posts) {
        if (posts.isEmpty) return const _EmptyPrompt(label: 'No posts found');
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: posts.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, i) {
            final p = posts[i];
            return ListTile(
              leading: CircleAvatar(
                backgroundImage: p.author.avatarUrl != null
                    ? CachedNetworkImageProvider(p.author.avatarUrl!)
                    : null,
                child: p.author.avatarUrl == null
                    ? Text(p.author.username[0].toUpperCase())
                    : null,
              ),
              title: Text(p.author.displayName ?? p.author.username,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: p.body != null
                  ? Text(p.body!,
                      maxLines: 2, overflow: TextOverflow.ellipsis)
                  : null,
              trailing: p.relatedAnime != null
                  ? Chip(
                      label: Text(p.relatedAnime!.displayTitle,
                          style: const TextStyle(fontSize: 10)),
                      padding: EdgeInsets.zero,
                    )
                  : null,
              onTap: () => context.push('/posts/${p.id}'),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _EmptyPrompt(label: e.toString()),
    );
  }
}

// ─── Shared empty state ──────────────────────────────────────────────────────

class _EmptyPrompt extends StatelessWidget {
  const _EmptyPrompt({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search, size: 56,
              color: Theme.of(context).colorScheme.outlineVariant),
          const SizedBox(height: 12),
          Text(label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
