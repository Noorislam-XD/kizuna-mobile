import '../../../anime/domain/models/anime.dart';
import '../../../auth/domain/models/user.dart';

/// Post model matching backend `PostRead`:
/// `{id, author, body?, image_urls[], related_anime?, like_count,
///   comment_count, created_at, updated_at, liked_by_me}`.
class Post {
  const Post({
    required this.id,
    required this.author,
    required this.imageUrls,
    required this.likeCount,
    required this.commentCount,
    required this.likedByMe,
    required this.createdAt,
    required this.updatedAt,
    this.body,
    this.relatedAnime,
    this.savedByMe = false,
  });

  final String id;
  final User author;
  final String? body;
  final List<String> imageUrls;
  final int likeCount;
  final int commentCount;
  final bool likedByMe;
  final bool savedByMe;
  final DateTime createdAt;
  final DateTime updatedAt;
  final AnimeSummary? relatedAnime;

  String? get firstImageUrl => imageUrls.isEmpty ? null : imageUrls.first;

  /// Optimistic posts use a synthesized `temp_*` id while a network
  /// `POST /api/v1/posts/` request is in flight. Replaced with the
  /// authoritative server response on success, or removed on failure.
  static const String optimisticIdPrefix = 'temp_';

  bool get isOptimistic => id.startsWith(optimisticIdPrefix);

  /// Builds a placeholder [Post] to render at the top of the feed while
  /// the create request is in flight. Counters start at zero and there
  /// are no images (image upload is not supported in the composer).
  factory Post.optimistic({
    required String id,
    required User author,
    required DateTime createdAt,
    String? body,
    List<String> imageUrls = const [],
    AnimeSummary? relatedAnime,
    bool likedByMe = false,
  }) {
    assert(
      id.startsWith(optimisticIdPrefix),
      'Optimistic post ids must start with "$optimisticIdPrefix".',
    );
    return Post(
      id: id,
      author: author,
      body: body,
      imageUrls: imageUrls,
      likeCount: 0,
      commentCount: 0,
      likedByMe: likedByMe,
      createdAt: createdAt,
      updatedAt: createdAt,
      relatedAnime: relatedAnime,
    );
  }

  factory Post.fromJson(Map<String, dynamic> json) {
    final rawImages = (json['image_urls'] as List?) ?? const [];
    return Post(
      id: json['id'] as String,
      author: User.fromJson(json['author'] as Map<String, dynamic>),
      body: json['body'] as String?,
      imageUrls: rawImages.map((e) => e as String).toList(growable: false),
      likeCount: (json['like_count'] as num?)?.toInt() ?? 0,
      commentCount: (json['comment_count'] as num?)?.toInt() ?? 0,
      likedByMe: json['liked_by_me'] as bool? ?? false,
      savedByMe: json['saved_by_me'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(
        (json['updated_at'] as String?) ?? json['created_at'] as String,
      ),
      relatedAnime: json['related_anime'] == null
          ? null
          : AnimeSummary.fromJson(
              json['related_anime'] as Map<String, dynamic>,
            ),
    );
  }
}

/// Comment model matching backend `CommentRead`.
class Comment {
  const Comment({
    required this.id,
    required this.postId,
    required this.author,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String postId;
  final User author;
  final String body;
  final DateTime createdAt;

  factory Comment.fromJson(Map<String, dynamic> json) => Comment(
        id: json['id'] as String,
        postId: json['post_id'] as String,
        author: User.fromJson(json['author'] as Map<String, dynamic>),
        body: json['body'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}
