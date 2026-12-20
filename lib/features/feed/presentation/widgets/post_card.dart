import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/feed_repository.dart';
import '../../domain/models/post.dart';
import 'comments_sheet.dart';
import 'package:kizuna/features/subscription/presentation/widgets/premium_badge.dart';

// ---------------------------------------------------------------------------
// PostCard
// ---------------------------------------------------------------------------

class PostCard extends ConsumerStatefulWidget {
  const PostCard({super.key, required this.post, required this.onChanged});

  final Post post;
  final VoidCallback onChanged;

  @override
  ConsumerState<PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<PostCard>
    with SingleTickerProviderStateMixin {
  late bool _liked = widget.post.likedByMe;
  late int _likeCount = widget.post.likeCount;
  bool _busy = false;

  late final AnimationController _heartAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  late final Animation<double> _heartScale =
      Tween<double>(begin: 1, end: 1.35).animate(
    CurvedAnimation(parent: _heartAnim, curve: Curves.elasticOut),
  );

  @override
  void dispose() {
    _heartAnim.dispose();
    super.dispose();
  }

  Future<void> _toggleLike() async {
    if (_busy) return;
    HapticFeedback.lightImpact();
    setState(() {
      _busy = true;
      _liked = !_liked;
      _likeCount += _liked ? 1 : -1;
    });
    if (_liked) {
      _heartAnim.forward().then((_) => _heartAnim.reverse());
    }
    final repo = ref.read(feedRepositoryProvider);
    try {
      final updated =
          _liked ? await repo.like(widget.post.id) : await repo.unlike(widget.post.id);
      if (mounted) {
        setState(() {
          _liked = updated.likedByMe;
          _likeCount = updated.likeCount;
        });
      }
      widget.onChanged();
    } catch (_) {
      setState(() {
        _liked = !_liked;
        _likeCount += _liked ? 1 : -1;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reportPost(BuildContext context, String postId) async {
    final rc = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Report post'),
        content: TextField(
          controller: rc,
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
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, rc.text.trim()),
              child: const Text('Submit')),
        ],
      ),
    );
    rc.dispose();
    if (reason == null || reason.isEmpty || !mounted) return;
    try {
      await ref.read(feedRepositoryProvider).reportPost(postId, reason);
      if (mounted) {
        messenger.showSnackBar(
            const SnackBar(content: Text('Report submitted. Thank you.')));
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final me = ref.watch(authControllerProvider).valueOrNull;
    final isAuthor = me != null && p.author.username == me.username;
    final body = p.body;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: cs.shadow.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: p.isOptimistic ? null : () => context.push('/posts/${p.id}'),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header: avatar + name + date ──
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => context.push('/user/${p.author.username}'),
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: cs.primaryContainer,
                      backgroundImage: p.author.avatarUrl != null
                          ? CachedNetworkImageProvider(p.author.avatarUrl!)
                          : null,
                      child: p.author.avatarUrl == null
                          ? Text(
                              p.author.username[0].toUpperCase(),
                              style: TextStyle(
                                  color: cs.onPrimaryContainer,
                                  fontWeight: FontWeight.bold),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: () =>
                              context.push('/user/${p.author.username}'),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  p.author.displayName ?? p.author.username,
                                  style: tt.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (p.author.isPremium)
                                const PremiumBadge(size: 12),
                            ],
                          ),
                        ),
                        if (p.relatedAnime != null)
                          GestureDetector(
                            onTap: () => context
                                .push('/anime/${p.relatedAnime!.anilistId}'),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.movie_outlined,
                                    size: 12,
                                    color: cs.primary),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    p.relatedAnime!.displayTitle,
                                    style: tt.labelSmall?.copyWith(
                                        color: cs.primary,
                                        fontWeight: FontWeight.w600),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Date + more menu
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _formatDate(p.createdAt),
                        style: tt.labelSmall
                            ?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      if (!isAuthor)
                        PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          icon: Icon(Icons.more_horiz,
                              size: 18, color: cs.onSurfaceVariant),
                          onSelected: (v) {
                            if (v == 'report') _reportPost(context, p.id);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                                value: 'report', child: Text('Report')),
                          ],
                        ),
                    ],
                  ),
                ],
              ),

              // ── Body text ──
              if (body != null && body.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  body,
                  style: tt.bodyMedium?.copyWith(height: 1.45),
                ),
              ],

              // ── Image(s) ──
              if (p.imageUrls.isNotEmpty) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: p.imageUrls.length == 1
                      ? AspectRatio(
                          aspectRatio: 16 / 9,
                          child: CachedNetworkImage(
                            imageUrl: p.imageUrls.first,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              color: cs.surfaceContainerHigh,
                            ),
                            errorWidget: (_, __, ___) =>
                                const Icon(Icons.broken_image),
                          ),
                        )
                      : SizedBox(
                          height: 200,
                          child: PageView.builder(
                            itemCount: p.imageUrls.length,
                            itemBuilder: (_, i) => CachedNetworkImage(
                              imageUrl: p.imageUrls[i],
                              fit: BoxFit.cover,
                              placeholder: (_, __) =>
                                  Container(color: cs.surfaceContainerHigh),
                              errorWidget: (_, __, ___) =>
                                  const Icon(Icons.broken_image),
                            ),
                          ),
                        ),
                ),
              ],

              // ── Action bar ──
              const SizedBox(height: 10),
              Row(
                children: [
                  // Like
                  ScaleTransition(
                    scale: _heartScale,
                    child: GestureDetector(
                      onTap: _toggleLike,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _liked ? Icons.favorite : Icons.favorite_border,
                            size: 20,
                            color: _liked ? Colors.redAccent : cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$_likeCount',
                            style: tt.labelMedium?.copyWith(
                              color: _liked
                                  ? Colors.redAccent
                                  : cs.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(width: 16),

                  // Comment
                  GestureDetector(
                    onTap: p.isOptimistic
                        ? null
                        : () => showCommentsSheet(context, p.id),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.mode_comment_outlined,
                            size: 20, color: cs.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Text(
                          '${p.commentCount}',
                          style: tt.labelMedium?.copyWith(
                              color: cs.onSurfaceVariant,
                              fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  // Share
                  GestureDetector(
                    onTap: () {
                      Clipboard.setData(
                          ClipboardData(text: 'kizuna://posts/${p.id}'));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Link copied'),
                            duration: Duration(seconds: 2)),
                      );
                    },
                    child: Icon(Icons.ios_share_outlined,
                        size: 20, color: cs.onSurfaceVariant),
                  ),

                  const SizedBox(width: 14),

                  // Bookmark
                  _BookmarkButton(post: p, onChanged: widget.onChanged),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final local = dt.toLocal();
    final diff = now.difference(local);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return DateFormat.MMMd().format(local);
  }
}

// ---------------------------------------------------------------------------
// Bookmark button
// ---------------------------------------------------------------------------

class _BookmarkButton extends ConsumerStatefulWidget {
  const _BookmarkButton({required this.post, required this.onChanged});
  final Post post;
  final VoidCallback onChanged;

  @override
  ConsumerState<_BookmarkButton> createState() => _BookmarkButtonState();
}

class _BookmarkButtonState extends ConsumerState<_BookmarkButton> {
  late bool _saved = widget.post.savedByMe;
  bool _busy = false;

  Future<void> _toggle() async {
    if (_busy) return;
    HapticFeedback.lightImpact();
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
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: widget.post.isOptimistic ? null : _toggle,
      child: Icon(
        _saved ? Icons.bookmark : Icons.bookmark_outline,
        size: 20,
        color: _saved ? cs.primary : cs.onSurfaceVariant,
      ),
    );
  }
}
