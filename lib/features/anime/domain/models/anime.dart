/// Anime models matching backend `app/schemas/anime.py`.
///
/// Backend's identity for an anime is `anilist_id` (an int) — there is no
/// internal UUID exposed. All title fields are optional.
class AnimeSummary {
  const AnimeSummary({
    required this.anilistId,
    this.titleRomaji,
    this.titleEnglish,
    this.titleNative,
    this.coverImageUrl,
    this.bannerImageUrl,
    this.format,
    this.status,
    this.episodes,
    this.averageScore,
    this.popularity,
    this.seasonYear,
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
  final int? episodes;

  /// AniList score is integer 0–100. Null when AniList has no score.
  final int? averageScore;
  final int? popularity;
  final int? seasonYear;
  final List<String> genres;

  String get displayTitle =>
      titleEnglish ?? titleRomaji ?? titleNative ?? 'Anime #$anilistId';

  factory AnimeSummary.fromJson(Map<String, dynamic> json) => AnimeSummary(
        anilistId: (json['anilist_id'] as num).toInt(),
        titleRomaji: json['title_romaji'] as String?,
        titleEnglish: json['title_english'] as String?,
        titleNative: json['title_native'] as String?,
        coverImageUrl: json['cover_image_url'] as String?,
        bannerImageUrl: json['banner_image_url'] as String?,
        format: json['format'] as String?,
        status: json['status'] as String?,
        episodes: (json['episodes'] as num?)?.toInt(),
        averageScore: (json['average_score'] as num?)?.toInt(),
        popularity: (json['popularity'] as num?)?.toInt(),
        seasonYear: (json['season_year'] as num?)?.toInt(),
        genres: ((json['genres'] as List?) ?? const []).cast<String>(),
      );
}

class AnimeDetail extends AnimeSummary {
  const AnimeDetail({
    required super.anilistId,
    super.titleRomaji,
    super.titleEnglish,
    super.titleNative,
    super.coverImageUrl,
    super.bannerImageUrl,
    super.format,
    super.status,
    super.episodes,
    super.averageScore,
    super.popularity,
    super.seasonYear,
    super.genres,
    this.description,
    this.characters = const [],
    this.streamingEpisodes = const [],
    this.nextAiringEpisode,
    this.relations = const [],
    this.recommendations = const [],
    this.stats,
  });

  final String? description;
  final List<CharacterEdge> characters;
  final List<StreamingEpisode> streamingEpisodes;
  final NextAiringEpisode? nextAiringEpisode;
  final List<RelationEdge> relations;
  final List<RecommendationNode> recommendations;
  final MediaStats? stats;

  factory AnimeDetail.fromJson(Map<String, dynamic> json) => AnimeDetail(
        anilistId: (json['anilist_id'] as num).toInt(),
        titleRomaji: json['title_romaji'] as String?,
        titleEnglish: json['title_english'] as String?,
        titleNative: json['title_native'] as String?,
        coverImageUrl: json['cover_image_url'] as String?,
        bannerImageUrl: json['banner_image_url'] as String?,
        format: json['format'] as String?,
        status: json['status'] as String?,
        episodes: (json['episodes'] as num?)?.toInt(),
        averageScore: (json['average_score'] as num?)?.toInt(),
        popularity: (json['popularity'] as num?)?.toInt(),
        seasonYear: (json['season_year'] as num?)?.toInt(),
        genres: ((json['genres'] as List?) ?? const []).cast<String>(),
        description: json['description'] as String?,
        characters: ((json['characters'] as List?) ?? const [])
            .map((e) => CharacterEdge.fromJson(e as Map<String, dynamic>))
            .toList(),
        streamingEpisodes: ((json['streaming_episodes'] as List?) ?? const [])
            .map((e) => StreamingEpisode.fromJson(e as Map<String, dynamic>))
            .toList(),
        nextAiringEpisode: json['next_airing_episode'] != null
            ? NextAiringEpisode.fromJson(json['next_airing_episode'] as Map<String, dynamic>)
            : null,
        relations: ((json['relations'] as List?) ?? const [])
            .map((e) => RelationEdge.fromJson(e as Map<String, dynamic>))
            .toList(),
        recommendations: ((json['recommendations'] as List?) ?? const [])
            .map((e) => RecommendationNode.fromJson(e as Map<String, dynamic>))
            .toList(),
        stats: json['stats'] != null ? MediaStats.fromJson(json['stats'] as Map<String, dynamic>) : null,
      );
}

class AnimeSearchPage {
  const AnimeSearchPage({
    required this.items,
    required this.page,
    required this.perPage,
    required this.hasNext,
  });

  final List<AnimeSummary> items;
  final int page;
  final int perPage;
  final bool hasNext;

  factory AnimeSearchPage.fromJson(Map<String, dynamic> json) {
    final raw = (json['items'] as List?) ?? const [];
    return AnimeSearchPage(
      items: raw
          .cast<Map<String, dynamic>>()
          .map(AnimeSummary.fromJson)
          .toList(growable: false),
      page: (json['page'] as num?)?.toInt() ?? 1,
      perPage: (json['per_page'] as num?)?.toInt() ?? raw.length,
      hasNext: json['has_next'] as bool? ?? false,
    );
  }
}

class CharacterName {
  const CharacterName({this.full, this.native, this.userPreferred});
  final String? full;
  final String? native;
  final String? userPreferred;

  factory CharacterName.fromJson(Map<String, dynamic> json) => CharacterName(
        full: json['full'] as String?,
        native: json['native'] as String?,
        userPreferred: json['userPreferred'] as String?,
      );
}

class CharacterImage {
  const CharacterImage({this.large, this.medium});
  final String? large;
  final String? medium;

  factory CharacterImage.fromJson(Map<String, dynamic> json) => CharacterImage(
        large: json['large'] as String?,
        medium: json['medium'] as String?,
      );
}

class CharacterNode {
  const CharacterNode({required this.id, this.name, this.image});
  final int id;
  final CharacterName? name;
  final CharacterImage? image;

  factory CharacterNode.fromJson(Map<String, dynamic> json) => CharacterNode(
        id: (json['id'] as num).toInt(),
        name: json['name'] != null ? CharacterName.fromJson(json['name'] as Map<String, dynamic>) : null,
        image: json['image'] != null ? CharacterImage.fromJson(json['image'] as Map<String, dynamic>) : null,
      );
}

class CharacterEdge {
  const CharacterEdge({this.role, this.node});
  final String? role;
  final CharacterNode? node;

  factory CharacterEdge.fromJson(Map<String, dynamic> json) => CharacterEdge(
        role: json['role'] as String?,
        node: json['node'] != null ? CharacterNode.fromJson(json['node'] as Map<String, dynamic>) : null,
      );
}

class StreamingEpisode {
  const StreamingEpisode({this.title, this.thumbnail, this.url, this.site});
  final String? title;
  final String? thumbnail;
  final String? url;
  final String? site;

  factory StreamingEpisode.fromJson(Map<String, dynamic> json) => StreamingEpisode(
        title: json['title'] as String?,
        thumbnail: json['thumbnail'] as String?,
        url: json['url'] as String?,
        site: json['site'] as String?,
      );
}

class NextAiringEpisode {
  const NextAiringEpisode({required this.airingAt, required this.timeUntilAiring, required this.episode});
  final int airingAt;
  final int timeUntilAiring;
  final int episode;

  factory NextAiringEpisode.fromJson(Map<String, dynamic> json) => NextAiringEpisode(
        airingAt: (json['airingAt'] as num).toInt(),
        timeUntilAiring: (json['timeUntilAiring'] as num).toInt(),
        episode: (json['episode'] as num).toInt(),
      );
}

class MediaCoverImage {
  const MediaCoverImage({this.extraLarge, this.large, this.medium});
  final String? extraLarge;
  final String? large;
  final String? medium;

  factory MediaCoverImage.fromJson(Map<String, dynamic> json) => MediaCoverImage(
        extraLarge: json['extraLarge'] as String?,
        large: json['large'] as String?,
        medium: json['medium'] as String?,
      );
}

class MediaRecommendationNode {
  const MediaRecommendationNode({
    required this.id,
    this.titleRomaji,
    this.titleEnglish,
    this.titleNative,
    this.coverImageUrl,
    this.format,
    this.type,
    this.averageScore,
    this.status,
  });
  final int id;
  final String? titleRomaji;
  final String? titleEnglish;
  final String? titleNative;
  final String? coverImageUrl;
  final String? format;
  final String? type;
  final int? averageScore;
  final String? status;

  String get displayTitle => titleEnglish ?? titleRomaji ?? titleNative ?? 'Anime #$id';

  factory MediaRecommendationNode.fromJson(Map<String, dynamic> json) {
    final title = json['title'] as Map<String, dynamic>? ?? const {};
    final cover = json['coverImage'] as Map<String, dynamic>? ?? const {};
    return MediaRecommendationNode(
      id: (json['id'] as num).toInt(),
      titleRomaji: title['romaji'] as String?,
      titleEnglish: title['english'] as String?,
      titleNative: title['native'] as String?,
      coverImageUrl: cover['extraLarge'] as String? ?? cover['large'] as String? ?? cover['medium'] as String?,
      format: json['format'] as String?,
      type: json['type'] as String?,
      averageScore: (json['averageScore'] as num?)?.toInt(),
      status: json['status'] as String?,
    );
  }
}

class RecommendationNode {
  const RecommendationNode({this.mediaRecommendation, this.rating});
  final MediaRecommendationNode? mediaRecommendation;
  final int? rating;

  factory RecommendationNode.fromJson(Map<String, dynamic> json) => RecommendationNode(
        mediaRecommendation: json['mediaRecommendation'] != null
            ? MediaRecommendationNode.fromJson(json['mediaRecommendation'] as Map<String, dynamic>)
            : null,
        rating: (json['rating'] as num?)?.toInt(),
      );
}

class RelationNode {
  const RelationNode({
    required this.id,
    this.titleRomaji,
    this.titleEnglish,
    this.titleNative,
    this.coverImageUrl,
    this.format,
    this.type,
    this.status,
  });
  final int id;
  final String? titleRomaji;
  final String? titleEnglish;
  final String? titleNative;
  final String? coverImageUrl;
  final String? format;
  final String? type;
  final String? status;

  String get displayTitle => titleEnglish ?? titleRomaji ?? titleNative ?? 'Media #$id';

  factory RelationNode.fromJson(Map<String, dynamic> json) {
    final title = json['title'] as Map<String, dynamic>? ?? const {};
    final cover = json['coverImage'] as Map<String, dynamic>? ?? const {};
    return RelationNode(
      id: (json['id'] as num).toInt(),
      titleRomaji: title['romaji'] as String?,
      titleEnglish: title['english'] as String?,
      titleNative: title['native'] as String?,
      coverImageUrl: cover['extraLarge'] as String? ?? cover['large'] as String? ?? cover['medium'] as String?,
      format: json['format'] as String?,
      type: json['type'] as String?,
      status: json['status'] as String?,
    );
  }
}

class RelationEdge {
  const RelationEdge({this.relationType, this.node});
  final String? relationType;
  final RelationNode? node;

  factory RelationEdge.fromJson(Map<String, dynamic> json) => RelationEdge(
        relationType: json['relationType'] as String?,
        node: json['node'] != null ? RelationNode.fromJson(json['node'] as Map<String, dynamic>) : null,
      );
}

class ScoreDistribution {
  const ScoreDistribution({this.score, this.amount});
  final int? score;
  final int? amount;

  factory ScoreDistribution.fromJson(Map<String, dynamic> json) => ScoreDistribution(
        score: (json['score'] as num?)?.toInt(),
        amount: (json['amount'] as num?)?.toInt(),
      );
}

class StatusDistribution {
  const StatusDistribution({this.status, this.amount});
  final String? status;
  final int? amount;

  factory StatusDistribution.fromJson(Map<String, dynamic> json) => StatusDistribution(
        status: json['status'] as String?,
        amount: (json['amount'] as num?)?.toInt(),
      );
}

class MediaStats {
  const MediaStats({this.scoreDistribution = const [], this.statusDistribution = const []});
  final List<ScoreDistribution> scoreDistribution;
  final List<StatusDistribution> statusDistribution;

  factory MediaStats.fromJson(Map<String, dynamic> json) => MediaStats(
        scoreDistribution: ((json['scoreDistribution'] as List?) ?? const [])
            .map((e) => ScoreDistribution.fromJson(e as Map<String, dynamic>))
            .toList(),
        statusDistribution: ((json['statusDistribution'] as List?) ?? const [])
            .map((e) => StatusDistribution.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
