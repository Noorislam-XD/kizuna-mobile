import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/feed_repository.dart';
import '../../domain/models/post.dart';
import '../widgets/post_card.dart';

// ---------------------------------------------------------------------------
// Paginated bookmarks notifier
// ---------------------------------------------------------------------------

class _BookmarksNotifier extends AutoDisposeAsyncNotifier<List<Post>> {
  static const _pageSize = 20;
  int _offset = 0;
  bool _hasMore = true;
  bool _loadingMore = false;

  @override
  Future<List<Post>> build() async {
    _offset = 0;
    _hasMore = true;
    _loadingMore = false;
    final page = await ref.read(feedRepositoryProvider).bookmarked(
          limit: _pageSize,
          offset: 0,
        );
    _offset = page.items.length;
    _hasMore = page.items.length >= _pageSize;
    return page.items;
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    final current = state.valueOrNull ?? const [];
    try {
      final page = await ref.read(feedRepositoryProvider).bookmarked(
            limit: _pageSize,
            offset: _offset,
          );
      _offset += page.items.length;
      _hasMore = page.items.length >= _pageSize;
      state = AsyncData([...current, ...page.items]);
    } catch (_) {
    } finally {
      _loadingMore = false;
    }
  }

  bool get hasMore => _hasMore;
}

final _bookmarksNotifierProvider =
    AutoDisposeAsyncNotifierProvider<_BookmarksNotifier, List<Post>>(
  _BookmarksNotifier.new,
);

// ---------------------------------------------------------------------------
// Page
// ---------------------------------------------------------------------------

class BookmarksPage extends ConsumerStatefulWidget {
  const BookmarksPage({super.key});

  @override
  ConsumerState<BookmarksPage> createState() => _BookmarksPageState();
}

class _BookmarksPageState extends ConsumerState<BookmarksPage> {
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 200) {
      ref.read(_bookmarksNotifierProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_bookmarksNotifierProvider);
    final notifier = ref.read(_bookmarksNotifierProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Saved Posts')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(_bookmarksNotifierProvider),
        child: async.when(
          data: (posts) {
            if (posts.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No saved posts yet.\nTap the bookmark icon on any post to save it.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            return ListView.separated(
              controller: _scrollCtrl,
              itemCount: posts.length + (notifier.hasMore ? 1 : 0),
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                if (i == posts.length) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                return PostCard(
                  post: posts[i],
                  onChanged: () => ref.invalidate(_bookmarksNotifierProvider),
                );
              },
            );
          },
          error: (e, _) => Center(child: Text(e.toString())),
          loading: () => const Center(child: CircularProgressIndicator()),
        ),
      ),
    );
  }
}
