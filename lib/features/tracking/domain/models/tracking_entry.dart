import '../../../anime/domain/models/anime.dart';
import '../../../manga/domain/models/manga.dart';

/// Mirrors backend enum `TrackingStatus`:
/// `watching | completed | paused | dropped | planning`.
enum TrackingStatus { watching, completed, paused, dropped, planning }

extension TrackingStatusX on TrackingStatus {
  String get apiValue => switch (this) {
        TrackingStatus.watching => 'watching',
        TrackingStatus.completed => 'completed',
        TrackingStatus.paused => 'paused',
        TrackingStatus.dropped => 'dropped',
        TrackingStatus.planning => 'planning',
      };

  String get label => switch (this) {
        TrackingStatus.watching => 'Watching',
        TrackingStatus.completed => 'Completed',
        TrackingStatus.paused => 'Paused',
        TrackingStatus.dropped => 'Dropped',
        TrackingStatus.planning => 'Planning',
      };

  static TrackingStatus fromApi(String s) => TrackingStatus.values.firstWhere(
        (v) => v.apiValue == s,
        orElse: () => TrackingStatus.planning,
      );
}

/// Mirrors backend `TrackingEntryRead`:
/// `{id, user_id, anilist_id, status, progress, score?, notes?,
///   started_at?, finished_at?, created_at, updated_at, anime?}`.
class TrackingEntry {
  const TrackingEntry({
    required this.id,
    required this.userId,
    required this.anilistId,
    required this.mediaType,
    required this.status,
    required this.progress,
    required this.createdAt,
    required this.updatedAt,
    this.score,
    this.notes,
    this.startedAt,
    this.finishedAt,
    this.anime,
    this.manga,
  });

  final String id;
  final String userId;
  final int anilistId;
  final String mediaType;
  final TrackingStatus status;

  /// Episodes watched. The backend field is `progress` (int >= 0).
  final int progress;
  final double? score;
  final String? notes;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final AnimeSummary? anime;
  final MangaSummary? manga;

  bool get isManga => mediaType == 'manga';
  String get displayTitle => isManga
      ? (manga?.displayTitle ?? 'Manga #$anilistId')
      : (anime?.displayTitle ?? 'Anime #$anilistId');
  String? get coverImageUrl =>
      isManga ? manga?.coverImageUrl : anime?.coverImageUrl;
  int? get totalProgress => isManga ? manga?.chapters : anime?.episodes;
  String get progressLabel => isManga ? 'Ch' : 'Ep';

  factory TrackingEntry.fromJson(Map<String, dynamic> json) => TrackingEntry(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        anilistId: (json['anilist_id'] as num).toInt(),
        mediaType: json['media_type'] as String? ?? 'anime',
        status: TrackingStatusX.fromApi(json['status'] as String),
        progress: (json['progress'] as num?)?.toInt() ?? 0,
        score: (json['score'] as num?)?.toDouble(),
        notes: json['notes'] as String?,
        startedAt: json['started_at'] == null
            ? null
            : DateTime.parse(json['started_at'] as String),
        finishedAt: json['finished_at'] == null
            ? null
            : DateTime.parse(json['finished_at'] as String),
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: DateTime.parse(json['updated_at'] as String),
        anime: json['anime'] == null
            ? null
            : AnimeSummary.fromJson(json['anime'] as Map<String, dynamic>),
        manga: json['manga'] == null
            ? null
            : MangaSummary.fromJson(json['manga'] as Map<String, dynamic>),
      );
}
