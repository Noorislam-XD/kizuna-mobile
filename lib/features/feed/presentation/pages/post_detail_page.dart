import 'package:kizuna/features/safety.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../profile/data/user_repository.dart';
import '../../data/feed_repository.dart';
import '../../domain/models/post.dart';
import '../widgets/edit_post_sheet.dart';

final _postDetailProvider = FutureProvider.autoDispose.family<Post, String>((
  ref,
  id,
) {
  return ref.read(feedRepositoryProvider).getPost(id);
});

final _relatedPostsProvider = FutureProvider.autoDispose
    .family<List<Post>, String>((ref, postId) async {
      final page = await ref
          .read(feedRepositoryProvider)
          .related(postId, limit: 6);
      return page.items;
    });

final _isFollowingDetailProvider = FutureProvider.autoDispose
    .family<bool, String>((ref, username) {
      return ref.read(userRepositoryProvider).isFollowing(username);
    });

final _postCommentsProvider = FutureProvider.autoDispose
    .family<List<Comment>, String>((ref, id) async {
      final page = await ref
          .read(feedRepositoryProvider)
          .comments(id, limit: 100);
      return page.items;
    });

void _showLikers(BuildContext context, String postId) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => _LikersSheet(postId: postId),
  );
}

class _LikersSheet extends ConsumerWidget {
  const _LikersSheet({required this.postId});
  final String postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final likersAsync = ref.watch(_likersProvider(postId));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text('Likes', style: Theme.of(context).textTheme.titleMedium),
        ),
        Expanded(
          child: likersAsync.when(
            data: (users) => users.isEmpty
                ? const Center(child: Text('No likes yet'))
                : ListView.builder(
                    itemCount: users.length,
                    itemBuilder: (_, i) {
                      final u = users[i];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundImage: u['avatar_url'] == null
                              ? null
                              : CachedNetworkImageProvider(
                                  u['avatar_url'] as String,
                                ),
                          child: u['avatar_url'] == null
                              ? Text((u['username'] as String)[0].toUpperCase())
                              : null,
                        ),
                        title: Text(
                          u['display_name'] as String? ??
                              u['username'] as String,
                        ),
                        subtitle: Text('@${u['username']}'),
                        onTap: () {
                          Navigator.of(context).pop();
                          context.push('/user/${u['username']}');
                        },
                      );
                    },
                  ),
            error: (e, _) => Center(child: Text(e.toString())),
            loading: () => const Center(child: CircularProgressIndicator()),
          ),
        ),
      ],
    );
  }
}

final _likersProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, postId) async {
      final raw = await ref.read(feedRepositoryProvider).likers(postId);
      return raw.cast<Map<String, dynamic>>();
    });

/// Full-screen view for a single post with inline comments.
class PostDetailPage extends ConsumerStatefulWidget {
  const PostDetailPage({super.key, required this.postId});

  final String postId;

  @override
  ConsumerState<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends ConsumerState<PostDetailPage> {
  final _controller = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _reportPost(String postId) async {
    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Report post'),
        content: TextField(
          controller: reasonController,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Why are you reporting this post?',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, reasonController.text.trim()),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    reasonController.dispose();
    if (reason == null || reason.isEmpty || !mounted) return;
    try {
      await ref.read(feedRepositoryProvider).reportPost(postId, reason);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report submitted. Thank you.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _deletePost(String postId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete post?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await ref.read(feedRepositoryProvider).delete(postId);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _submit() async {
    if (!await ensureTerms(context, ref) || !mounted) return;
    final body = _controller.text.trim();
    if (body.isEmpty || _submitting) return;
    setState(() => _submitting = true);
    try {
      await ref.read(feedRepositoryProvider).addComment(widget.postId, body);
      _controller.clear();
      ref.invalidate(_postCommentsProvider(widget.postId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final postAsync = ref.watch(_postDetailProvider(widget.postId));
    final commentsAsync = ref.watch(_postCommentsProvider(widget.postId));
    final me = ref.watch(authControllerProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Post'),
        actions: [
          postAsync.whenOrNull(
                data: (p) {
                  final isAuthor = p.author.username == me?.username;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _DetailBookmarkButton(
                        post: p,
                        onChanged: () {
                          ref.invalidate(_postDetailProvider(widget.postId));
                        },
                      ),
                      PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'edit') {
                            final updated = await showEditPostSheet(context, p);
                            if (updated != null) {
                              ref.invalidate(
                                _postDetailProvider(widget.postId),
                              );
                            }
                          } else if (v == 'delete') {
                            _deletePost(p.id);
                          } else if (v == 'report') {
                            _reportPost(p.id);
                          }
                        },
                        itemBuilder: (_) => [
                          if (isAuthor) ...[
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit'),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                          ] else
                            const PopupMenuItem(
                              value: 'report',
                              child: Text('Report'),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ) ??
              const SizedBox.shrink(),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: postAsync.when(
              data: (p) => CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: _PostHeader(post: p, postId: widget.postId),
                  ),
                  if (p.relatedAnime != null)
                    SliverToBoxAdapter(
                      child: _RelatedPostsSection(
                        postId: widget.postId,
                        anilistId: p.relatedAnime!.anilistId,
                        animeTitle: p.relatedAnime!.displayTitle,
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        'Comments',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ),
                  commentsAsync.when(
                    data: (comments) => comments.isEmpty
                        ? const SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: Text('No comments yet.'),
                            ),
                          )
                        : SliverList.separated(
                            itemCount: comments.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (_, i) => _CommentRow(
                              comment: comments[i],
                              postId: widget.postId,
                            ),
                          ),
                    error: (e, _) => SliverToBoxAdapter(
                      child: Center(child: Text(e.toString())),
                    ),
                    loading: () => const SliverToBoxAdapter(
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 8)),
                ],
              ),
              error: (e, _) => Center(child: Text(e.toString())),
              loading: () => const Center(child: CircularProgressIndicator()),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: EdgeInsets.fromLTRB(
              12,
              8,
              12,
              12 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      hintText: 'Add a comment…',
                      isDense: true,
                    ),
                    maxLines: 3,
                    minLines: 1,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _submitting ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PostHeader extends ConsumerWidget {
  const _PostHeader({required this.post, required this.postId});

  final Post post;
  final String postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(authControllerProvider).valueOrNull;
    final p = post;
    final isOwn = me?.username == p.author.username;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: GestureDetector(
            onTap: () => context.push('/user/${p.author.username}'),
            child: CircleAvatar(
              backgroundImage: p.author.avatarUrl == null
                  ? null
                  : CachedNetworkImageProvider(p.author.avatarUrl!),
              child: p.author.avatarUrl == null
                  ? Text(p.author.username[0].toUpperCase())
                  : null,
            ),
          ),
          title: GestureDetector(
            onTap: () => context.push('/user/${p.author.username}'),
            child: Text(
              p.author.displayName ?? p.author.username,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          subtitle: Text(
            DateFormat.yMMMd().add_jm().format(p.createdAt.toLocal()),
          ),
          trailing: isOwn
              ? null
              : _DetailFollowButton(username: p.author.username),
        ),
        if (p.relatedAnime != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: GestureDetector(
              onTap: () => context.push('/anime/${p.relatedAnime!.anilistId}'),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.movie_outlined,
                    size: 14,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      p.relatedAnime!.displayTitle,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (p.imageUrls.isNotEmpty)
          p.imageUrls.length == 1
              ? CachedNetworkImage(
                  imageUrl: p.imageUrls.first,
                  fit: BoxFit.cover,
                )
              : SizedBox(
                  height: 260,
                  child: PageView.builder(
                    itemCount: p.imageUrls.length,
                    itemBuilder: (_, i) => CachedNetworkImage(
                      imageUrl: p.imageUrls[i],
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
        if (p.body != null && p.body!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(p.body!),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Row(
            children: [
              const Icon(Icons.favorite_border, size: 18),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: p.likeCount == 0
                    ? null
                    : () => _showLikers(context, p.id),
                child: Text(
                  '${p.likeCount} likes',
                  style: p.likeCount > 0
                      ? TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 16),
              const Icon(Icons.mode_comment_outlined, size: 18),
              const SizedBox(width: 4),
              Text('${p.commentCount} comments'),
              const Spacer(),
              IconButton(
                tooltip: 'Share',
                icon: const Icon(Icons.ios_share_outlined, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(text: 'kizuna://posts/${p.id}'),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Link copied to clipboard'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Follow button (compact) — shown in PostHeader trailing for non-own posts
// ---------------------------------------------------------------------------

class _DetailFollowButton extends ConsumerStatefulWidget {
  const _DetailFollowButton({required this.username});
  final String username;

  @override
  ConsumerState<_DetailFollowButton> createState() =>
      _DetailFollowButtonState();
}

class _DetailFollowButtonState extends ConsumerState<_DetailFollowButton> {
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
      ref.invalidate(_isFollowingDetailProvider(widget.username));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_isFollowingDetailProvider(widget.username));
    return async.when(
      data: (isFollowing) => _busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : TextButton(
              onPressed: () => _toggle(isFollowing),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
              ),
              child: Text(
                isFollowing ? 'Following' : 'Follow',
                style: TextStyle(
                  color: isFollowing
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
      error: (_, __) => const SizedBox.shrink(),
      loading: () => const SizedBox.shrink(),
    );
  }
}

// ---------------------------------------------------------------------------
// Related posts — posts about the same anime (shown when post has relatedAnime)
// ---------------------------------------------------------------------------

class _RelatedPostsSection extends ConsumerWidget {
  const _RelatedPostsSection({
    required this.postId,
    required this.anilistId,
    required this.animeTitle,
  });

  final String postId;
  final int anilistId;
  final String animeTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_relatedPostsProvider(postId));
    return async.when(
      data: (posts) {
        if (posts.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'More about $animeTitle',
                      style: Theme.of(context).textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.push('/posts/by-anime/$anilistId'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('See all'),
                  ),
                ],
              ),
            ),
            for (final p in posts.take(5))
              InkWell(
                onTap: () => context.push('/posts/${p.id}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundImage: p.author.avatarUrl == null
                            ? null
                            : CachedNetworkImageProvider(p.author.avatarUrl!),
                        child: p.author.avatarUrl == null
                            ? Text(
                                p.author.username[0].toUpperCase(),
                                style: const TextStyle(fontSize: 11),
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: RichText(
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          text: TextSpan(
                            style: DefaultTextStyle.of(context).style,
                            children: [
                              TextSpan(
                                text: p.author.displayName ?? p.author.username,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              if (p.body != null && p.body!.isNotEmpty)
                                TextSpan(
                                  text: '  ${p.body}',
                                  style: const TextStyle(fontSize: 13),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (p.firstImageUrl != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: CachedNetworkImage(
                              imageUrl: p.firstImageUrl!,
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            const Divider(height: 1),
          ],
        );
      },
      error: (_, __) => const SizedBox.shrink(),
      loading: () => const SizedBox.shrink(),
    );
  }
}

class _DetailBookmarkButton extends ConsumerStatefulWidget {
  const _DetailBookmarkButton({required this.post, required this.onChanged});
  final Post post;
  final VoidCallback onChanged;

  @override
  ConsumerState<_DetailBookmarkButton> createState() =>
      _DetailBookmarkButtonState();
}

class _DetailBookmarkButtonState extends ConsumerState<_DetailBookmarkButton> {
  late bool _saved = widget.post.savedByMe;
  bool _busy = false;

  Future<void> _toggle() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _saved = !_saved;
    });
    final repo = ref.read(feedRepositoryProvider);
    try {
      if (_saved) {
        await repo.bookmark(widget.post.id);
      } else {
        await repo.unbookmark(widget.post.id);
      }
      widget.onChanged();
    } catch (_) {
      setState(() => _saved = !_saved);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: _toggle,
      icon: Icon(
        _saved ? Icons.bookmark : Icons.bookmark_border,
        color: _saved ? Theme.of(context).colorScheme.primary : null,
      ),
      tooltip: _saved ? 'Unsave' : 'Save',
    );
  }
}

class _CommentRow extends ConsumerWidget {
  const _CommentRow({required this.comment, required this.postId});

  final Comment comment;
  final String postId;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete comment?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    try {
      await ref.read(feedRepositoryProvider).deleteComment(comment.id);
      ref.invalidate(_postCommentsProvider(postId));
      ref.invalidate(_postDetailProvider(postId));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(authControllerProvider).valueOrNull;
    final isOwn = me?.username == comment.author.username;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => context.push('/user/${comment.author.username}'),
            child: CircleAvatar(
              radius: 16,
              backgroundImage: comment.author.avatarUrl == null
                  ? null
                  : CachedNetworkImageProvider(comment.author.avatarUrl!),
              child: comment.author.avatarUrl == null
                  ? Text(comment.author.username[0].toUpperCase())
                  : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    style: DefaultTextStyle.of(context).style,
                    children: [
                      TextSpan(
                        text:
                            comment.author.displayName ??
                            comment.author.username,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const TextSpan(text: '  '),
                      TextSpan(text: comment.body),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  DateFormat.MMMd().add_jm().format(
                    comment.createdAt.toLocal(),
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (isOwn)
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 18),
              tooltip: 'Delete comment',
              visualDensity: VisualDensity.compact,
              onPressed: () => _delete(context, ref),
            ),
        ],
      ),
    );
  }
}
