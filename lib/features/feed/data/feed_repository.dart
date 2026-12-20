import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/pagination.dart';
import '../../anime/domain/models/anime.dart';
import '../../auth/domain/models/user.dart';
import '../domain/models/discover_feed.dart';
import '../domain/models/post.dart';

class FeedRepository {
  FeedRepository(this._client);

  final ApiClient _client;

  /// Backend uses cursor pagination (`limit`, `before` post id) and returns
  /// a `CursorPage[PostRead]` envelope.
  Future<CursorPage<Post>> home({int limit = 20, String? before}) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/posts/feed',
      query: {'limit': limit, if (before != null) 'before': before},
    );
    return CursorPage.fromJson(res.data!, Post.fromJson);
  }

  Future<CursorPage<Post>> discover({int limit = 20, String? before}) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/posts/discover',
      query: {'limit': limit, if (before != null) 'before': before},
    );
    return CursorPage.fromJson(res.data!, Post.fromJson);
  }

  Future<JikanDiscoverFeed> jikanDiscover({
    int limit = 10,
    int page = 1,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/discover/catalogue',
      query: {'limit': limit, 'page': page},
    );
    return JikanDiscoverFeed.fromJson(res.data!);
  }

  /// `PostCreate` requires either non-empty body OR at least one image URL.
  Future<Post> create({
    String? body,
    List<String> imageUrls = const [],
    int? relatedAnilistId,
  }) async {
    final res = await _client.post<Map<String, dynamic>>(
      '/api/v1/posts/',
      data: {
        if (body != null && body.isNotEmpty) 'body': body,
        'image_urls': imageUrls,
        if (relatedAnilistId != null) 'related_anilist_id': relatedAnilistId,
      },
    );
    return Post.fromJson(res.data!);
  }

  Future<Post> like(String postId) async {
    final res = await _client.post<Map<String, dynamic>>(
      '/api/v1/posts/$postId/like',
    );
    return Post.fromJson(res.data!);
  }

  Future<Post> unlike(String postId) async {
    final res = await _client.delete<Map<String, dynamic>>(
      '/api/v1/posts/$postId/like',
    );
    return Post.fromJson(res.data!);
  }

  Future<Post> updatePost(
    String postId, {
    String? body,
    List<String>? imageUrls,
  }) async {
    final res = await _client.patch<Map<String, dynamic>>(
      '/api/v1/posts/$postId',
      data: {
        if (body != null) 'body': body,
        if (imageUrls != null) 'image_urls': imageUrls,
      },
    );
    return Post.fromJson(res.data!);
  }

  Future<void> delete(String postId) async {
    await _client.delete<void>('/api/v1/posts/$postId');
  }

  Future<Page<Comment>> comments(
    String postId, {
    int limit = 50,
    int offset = 0,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/posts/$postId/comments',
      query: {'limit': limit, 'offset': offset},
    );
    return Page.fromJson(res.data!, Comment.fromJson);
  }

  Future<Comment> addComment(String postId, String body) async {
    final res = await _client.post<Map<String, dynamic>>(
      '/api/v1/posts/$postId/comments',
      data: {'body': body},
    );
    return Comment.fromJson(res.data!);
  }

  Future<Post> getPost(String postId) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/posts/$postId',
    );
    return Post.fromJson(res.data!);
  }

  Future<void> deleteComment(String commentId) async {
    await _client.delete<void>('/api/v1/posts/comments/$commentId');
  }

  /// Upload images using the backend's presigned upload flow.
  Future<List<String>> uploadImages(List<dynamic> files) async {
    final List<String> urls = [];
    final dio = Dio();

    for (final file in files) {
      if (file is! File) continue;

      // Determine content type
      final path = file.path.toLowerCase();
      String contentType = 'image/jpeg';
      if (path.endsWith('.png')) {
        contentType = 'image/png';
      } else if (path.endsWith('.gif')) {
        contentType = 'image/gif';
      } else if (path.endsWith('.webp')) {
        contentType = 'image/webp';
      }

      final length = await file.length();

      // 1. Request presigned URL
      final presignRes = await _client.post<Map<String, dynamic>>(
        '/api/v1/upload/presign',
        data: {
          'kind': 'post',
          'content_type': contentType,
          'size_bytes': length,
        },
      );

      final data = presignRes.data!;
      final uploadUrl = data['upload_url'] as String;
      final publicUrl = data['public_url'] as String;
      final headers = Map<String, String>.from(data['headers'] as Map);

      // 2. Put file stream directly to presigned URL
      await dio.put<void>(
        uploadUrl,
        data: file.openRead(),
        options: Options(headers: headers, contentType: contentType),
      );

      urls.add(publicUrl);
    }
    return urls;
  }

  /// `GET /api/v1/posts/search?query=…` → `Page[PostRead]`.
  Future<List<Post>> searchPosts(
    String query, {
    int limit = 20,
    int offset = 0,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/posts/search',
      query: {'query': query, 'limit': limit, 'offset': offset},
    );
    return Page.fromJson(res.data!, Post.fromJson).items;
  }

  /// `GET /api/v1/posts/by-anime/{anilist_id}` → `Page[PostRead]`.
  Future<Page<Post>> byAnime(
    int anilistId, {
    int limit = 10,
    int offset = 0,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/posts/by-anime/$anilistId',
      query: {'limit': limit, 'offset': offset},
    );
    return Page.fromJson(res.data!, Post.fromJson);
  }

  /// `GET /api/v1/posts/by-user/{username}` → `Page[PostRead]`.
  Future<Page<Post>> byUser(
    String username, {
    int limit = 10,
    int offset = 0,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/posts/by-user/$username',
      query: {'limit': limit, 'offset': offset},
    );
    return Page.fromJson(res.data!, Post.fromJson);
  }

  /// `POST /api/v1/posts/{id}/bookmark` → saves the post.
  Future<void> bookmark(String postId) async {
    await _client.post<void>('/api/v1/posts/$postId/bookmark');
  }

  /// `DELETE /api/v1/posts/{id}/bookmark` → unsaves the post.
  Future<void> unbookmark(String postId) async {
    await _client.delete<void>('/api/v1/posts/$postId/bookmark');
  }

  /// `GET /api/v1/posts/bookmarked` → saved posts page.
  Future<Page<Post>> bookmarked({int limit = 20, int offset = 0}) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/posts/bookmarked',
      query: {'limit': limit, 'offset': offset},
    );
    return Page.fromJson(res.data!, Post.fromJson);
  }

  /// `GET /api/v1/posts/{id}/likes` → list of users who liked the post.
  Future<List<dynamic>> likers(String postId, {int limit = 50}) async {
    final res = await _client.get<List<dynamic>>(
      '/api/v1/posts/$postId/likes',
      query: {'limit': limit},
    );
    return res.data ?? const [];
  }

  /// `GET /api/v1/posts/trending` → `Page[PostRead]` by like_count desc.
  Future<Page<Post>> trending({int limit = 20, int offset = 0}) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/posts/trending',
      query: {'limit': limit, 'offset': offset},
    );
    return Page.fromJson(res.data!, Post.fromJson);
  }

  /// `POST /api/v1/posts/{post_id}/report` → report a post.
  Future<void> reportPost(String postId, String reason) async {
    await _client.post<Map<String, dynamic>>(
      '/api/v1/posts/$postId/report',
      data: {'reason': reason},
    );
  }

  /// `GET /api/v1/posts/{post_id}/related` → posts about the same anime,
  /// excluding [postId] itself.
  Future<Page<Post>> related(
    String postId, {
    int limit = 10,
    int offset = 0,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/posts/$postId/related',
      query: {'limit': limit, 'offset': offset},
    );
    return Page.fromJson(res.data!, Post.fromJson);
  }
}

final feedRepositoryProvider = Provider<FeedRepository>((ref) {
  return FeedRepository(ref.watch(apiClientProvider));
});

/// Holds the home feed list and exposes mutations for optimistic UI:
/// [insertTop] places a temp post at the top, [replace] swaps it for the
/// server's authoritative copy, and [remove] rolls back on failure.
class HomeFeedController extends AutoDisposeAsyncNotifier<List<Post>> {
  @override
  Future<List<Post>> build() async {
    final page = await ref.watch(feedRepositoryProvider).home();
    return page.items;
  }

  void insertTop(Post post) {
    final current = state.valueOrNull ?? const <Post>[];
    state = AsyncData<List<Post>>([post, ...current]);
  }

  void replace(String id, Post post) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData<List<Post>>([
      for (final p in current)
        if (p.id == id) post else p,
    ]);
  }

  void remove(String id) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData<List<Post>>(
      current.where((p) => p.id != id).toList(growable: false),
    );
  }

  /// Optimistically insert a temp post, then submit. On success, swap in
  /// the authoritative post; on failure, remove the temp and rethrow so
  /// the caller can surface an error to the user.
  Future<Post> createPost({
    required User author,
    String body = '',
    AnimeSummary? relatedAnime,
    List<String> imageUrls = const [],
  }) async {
    final tempId =
        '${Post.optimisticIdPrefix}${DateTime.now().millisecondsSinceEpoch}';
    final tempPost = Post.optimistic(
      id: tempId,
      author: author,
      body: body.isNotEmpty ? body : null,
      imageUrls: imageUrls,
      relatedAnime: relatedAnime,
      createdAt: DateTime.now(),
    );
    insertTop(tempPost);
    try {
      final created = await ref
          .read(feedRepositoryProvider)
          .create(
            body: body.isNotEmpty ? body : null,
            imageUrls: imageUrls,
            relatedAnilistId: relatedAnime?.anilistId,
          );
      replace(tempId, created);
      return created;
    } catch (_) {
      remove(tempId);
      rethrow;
    }
  }
}

final homeFeedProvider =
    AutoDisposeAsyncNotifierProvider<HomeFeedController, List<Post>>(
      HomeFeedController.new,
    );

class JikanDiscoverController
    extends AutoDisposeAsyncNotifier<JikanDiscoverFeed> {
  int _revision = 0;

  @override
  Future<JikanDiscoverFeed> build() {
    final revision = ++_revision;
    ref.onDispose(() {
      if (_revision == revision) _revision++;
    });
    return ref.watch(feedRepositoryProvider).jikanDiscover();
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (current == null || !current.hasNext) return;
    final revision = _revision;
    final next = await ref
        .read(feedRepositoryProvider)
        .jikanDiscover(page: current.page + 1);
    if (revision != _revision || !identical(current, state.asData?.value)) {
      return;
    }
    if (next.page != current.page + 1) {
      throw StateError('Unexpected catalogue page');
    }
    final extra = next.sections.where((s) => s.items.isNotEmpty).toList();
    state = AsyncData(
      JikanDiscoverFeed(
        source: current.source,
        page: next.page,
        hasNext: next.hasNext && extra.isNotEmpty,
        sections: [
          ...current.sections,
          for (final section in extra)
            JikanDiscoverSection(
              title: '${section.title} · ${next.page}',
              subtitle: section.subtitle,
              items: section.items,
            ),
        ],
      ),
    );
  }
}

final jikanDiscoverProvider =
    AutoDisposeAsyncNotifierProvider<
      JikanDiscoverController,
      JikanDiscoverFeed
    >(JikanDiscoverController.new);
