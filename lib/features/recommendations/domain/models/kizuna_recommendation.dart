class KizunaRecommendation {
  const KizunaRecommendation({
    required this.title,
    this.englishTitle,
    required this.type,
    this.year,
    required this.reason,
    required this.matchScore,
    this.genres = const [],
    this.malId,
    this.anilistId,
    required this.mediaType,
  });

  final String title;
  final String? englishTitle;
  final String type;
  final int? year;
  final String reason;
  final double matchScore;
  final List<String> genres;
  final int? malId;
  final int? anilistId;
  final String mediaType;

  String get displayTitle =>
      englishTitle?.isNotEmpty == true ? englishTitle! : title;

  factory KizunaRecommendation.fromJson(Map<String, dynamic> json) {
    return KizunaRecommendation(
      title: json['title'] as String? ?? 'Untitled',
      englishTitle: json['english_title'] as String?,
      type: json['type'] as String? ?? 'TV',
      year: (json['year'] as num?)?.toInt(),
      reason: json['reason'] as String? ?? '',
      matchScore: (json['match_score'] as num?)?.toDouble() ?? 0,
      genres: ((json['genres'] as List?) ?? const []).cast<String>(),
      malId: (json['mal_id'] as num?)?.toInt(),
      anilistId: (json['anilist_id'] as num?)?.toInt(),
      mediaType: json['media_type'] as String? ?? 'anime',
    );
  }
}
