import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/feed_repository.dart';
import '../../domain/models/post.dart';
import '../widgets/post_card.dart';

final _postSearchQueryProvider = StateProvider.autoDispose<String>((_) => '');

final _postSearchProvider = FutureProvider.autoDispose<List<Post>>((ref) async {
  final q = ref.watch(_postSearchQueryProvider);
  if (q.trim().length < 2) return const [];
  final res = await ref.read(feedRepositoryProvider).searchPosts(q.trim());
  return res;
});

/// Search posts by keyword. Accessible from the feed page header.
class PostSearchPage extends ConsumerStatefulWidget {
  const PostSearchPage({super.key});

  @override
  ConsumerState<PostSearchPage> createState() => _PostSearchPageState();
}

class _PostSearchPageState extends ConsumerState<PostSearchPage> {
  final _ctrl = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      ref.read(_postSearchQueryProvider.notifier).state = v;
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(_postSearchQueryProvider);
    final results = ref.watch(_postSearchProvider);
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          onChanged: _onChanged,
          decoration: const InputDecoration(
            hintText: 'Search posts…',
            border: InputBorder.none,
          ),
        ),
      ),
      body: query.trim().length < 2
          ? const Center(child: Text('Type at least 2 characters.'))
          : results.when(
              data: (posts) {
                if (posts.isEmpty) {
                  return const Center(child: Text('No posts found.'));
                }
                return ListView.separated(
                  itemCount: posts.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) => PostCard(
                    post: posts[i],
                    onChanged: () => ref.refresh(_postSearchProvider.future),
                  ),
                );
              },
              error: (e, _) => Center(child: Text(e.toString())),
              loading: () => const Center(child: CircularProgressIndicator()),
            ),
    );
  }
}
