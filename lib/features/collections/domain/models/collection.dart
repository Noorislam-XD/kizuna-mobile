import '../../../anime/domain/models/anime.dart';
import '../../../manga/domain/models/manga.dart';

/// Mirrors backend `CollectionItemRead`:
/// `{id, anilist_id, position, note?, anime?, created_at}`.
class CollectionItem {
  const CollectionItem({
    required this.id,
    required this.anilistId,
    required this.position,
    required this.createdAt,
    this.mediaType = 'anime',
    this.note,
    this.anime,
    this.manga,
  });

  final String id;
  final int anilistId;
  final int position;
  final String mediaType;
  final String? note;
  final AnimeSummary? anime;
  final MangaSummary? manga;
  final DateTime createdAt;

  factory CollectionItem.fromJson(Map<String, dynamic> json) => CollectionItem(
        id: json['id'] as String,
        anilistId: (json['anilist_id'] as num).toInt(),
        position: (json['position'] as num?)?.toInt() ?? 0,
        mediaType: json['media_type'] as String? ?? 'anime',
        note: json['note'] as String?,
        anime: json['anime'] == null
            ? null
            : AnimeSummary.fromJson(json['anime'] as Map<String, dynamic>),
        manga: json['manga'] == null
            ? null
            : MangaSummary.fromJson(json['manga'] as Map<String, dynamic>),
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

/// Mirrors backend `CollectionRead` and `CollectionDetail` (which adds
/// `items[]`).
class Collection {
  const Collection({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.isPublic,
    required this.itemCount,
    required this.createdAt,
    required this.updatedAt,
    this.mediaType = 'anime',
    this.description,
    this.coverImageUrl,
    this.items = const [],
  });

  final String id;
  final String ownerId;
  final String title;
  final String? description;
  final String? coverImageUrl;
  final bool isPublic;
  final String mediaType;
  final int itemCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<CollectionItem> items;

  factory Collection.fromJson(Map<String, dynamic> json) => Collection(
        id: json['id'] as String,
        ownerId: json['owner_id'] as String,
        title: json['title'] as String,
        description: json['description'] as String?,
        coverImageUrl: json['cover_image_url'] as String?,
        isPublic: json['is_public'] as bool? ?? true,
        mediaType: json['media_type'] as String? ?? 'anime',
        itemCount: (json['item_count'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: DateTime.parse(json['updated_at'] as String),
        items: ((json['items'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(CollectionItem.fromJson)
            .toList(growable: false),
      );
}
