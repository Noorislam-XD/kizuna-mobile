import 'package:kizuna/features/anime/domain/models/anime.dart';

class MangaSummary {
  const MangaSummary({
    required this.anilistId,
    this.titleRomaji,
    this.titleEnglish,
    this.titleNative,
    this.coverImageUrl,
    this.bannerImageUrl,
    this.format,
    this.status,
    this.chapters,
    this.volumes,
    this.averageScore,
    this.popularity,
    this.startYear,
    this.genres = const [],
  });

  final int anilistId;
  final String? titleRomaji;
  final String? titleEnglish;
  final String? titleNative;
  final String? coverImageUrl;
  final String? bannerImageUrl;
  final String? format;
  final String? status;
  final int? chapters;
  final int? volumes;
  final int? averageScore;
  final int? popularity;
  final int? startYear;
  final List<String> genres;

  String get displayTitle =>
      titleEnglish ?? titleRomaji ?? titleNative ?? 'Manga #$anilistId';

  factory MangaSummary.fromJson(Map<String, dynamic> json) => MangaSummary(
        anilistId: (json['anilist_id'] as num).toInt(),
        titleRomaji: json['title_romaji'] as String?,
        titleEnglish: json['title_english'] as String?,
        titleNative: json['title_native'] as String?,
        coverImageUrl: json['cover_image_url'] as String?,
        bannerImageUrl: json['banner_image_url'] as String?,
        format: json['format'] as String?,
        status: json['status'] as String?,
        chapters: (json['chapters'] as num?)?.toInt(),
        volumes: (json['volumes'] as num?)?.toInt(),
        averageScore: (json['average_score'] as num?)?.toInt(),
        popularity: (json['popularity'] as num?)?.toInt(),
        startYear: (json['start_year'] as num?)?.toInt(),
        genres: ((json['genres'] as List?) ?? const []).cast<String>(),
      );
}

class MangaDetail extends MangaSummary {
  const MangaDetail({
    required super.anilistId,
    super.titleRomaji,
    super.titleEnglish,
    super.titleNative,
    super.coverImageUrl,
    super.bannerImageUrl,
    super.format,
    super.status,
    super.chapters,
    super.volumes,
    super.averageScore,
    super.popularity,
    super.startYear,
    super.genres,
    this.description,
    this.characters = const [],
    this.relations = const [],
    this.recommendations = const [],
    this.stats,
  });

  final String? description;
  final List<CharacterEdge> characters;
  final List<RelationEdge> relations;
  final List<RecommendationNode> recommendations;
  final MediaStats? stats;

  factory MangaDetail.fromJson(Map<String, dynamic> json) => MangaDetail(
        anilistId: (json['anilist_id'] as num).toInt(),
        titleRomaji: json['title_romaji'] as String?,
        titleEnglish: json['title_english'] as String?,
        titleNative: json['title_native'] as String?,
        coverImageUrl: json['cover_image_url'] as String?,
        bannerImageUrl: json['banner_image_url'] as String?,
        format: json['format'] as String?,
        status: json['status'] as String?,
        chapters: (json['chapters'] as num?)?.toInt(),
        volumes: (json['volumes'] as num?)?.toInt(),
        averageScore: (json['average_score'] as num?)?.toInt(),
        popularity: (json['popularity'] as num?)?.toInt(),
        startYear: (json['start_year'] as num?)?.toInt(),
        genres: ((json['genres'] as List?) ?? const []).cast<String>(),
        description: json['description'] as String?,
        characters: ((json['characters'] as List?) ?? const [])
            .map((e) => CharacterEdge.fromJson(e as Map<String, dynamic>))
            .toList(),
        relations: ((json['relations'] as List?) ?? const [])
            .map((e) => RelationEdge.fromJson(e as Map<String, dynamic>))
            .toList(),
        recommendations: ((json['recommendations'] as List?) ?? const [])
            .map((e) => RecommendationNode.fromJson(e as Map<String, dynamic>))
            .toList(),
        stats: json['stats'] != null ? MediaStats.fromJson(json['stats'] as Map<String, dynamic>) : null,
      );
}

class MangaSearchPage {
  const MangaSearchPage({
    required this.items,
    required this.page,
    required this.perPage,
    required this.hasNext,
  });

  final List<MangaSummary> items;
  final int page;
  final int perPage;
  final bool hasNext;

  factory MangaSearchPage.fromJson(Map<String, dynamic> json) {
    final raw = (json['items'] as List?) ?? const [];
    return MangaSearchPage(
      items: raw
          .cast<Map<String, dynamic>>()
          .map(MangaSummary.fromJson)
          .toList(growable: false),
      page: (json['page'] as num?)?.toInt() ?? 1,
      perPage: (json['per_page'] as num?)?.toInt() ?? raw.length,
      hasNext: json['has_next'] as bool? ?? false,
    );
  }
}
