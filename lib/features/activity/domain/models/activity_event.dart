import '../../../anime/domain/models/anime.dart';

/// Event types emitted by the backend's TrackingService.
/// Matches the `event_type` strings in `app/services/tracking.py`.
enum ActivityEventType {
  statusChanged,
  progressUpdated,
  scoreSet,
  unknown;

  static ActivityEventType fromApi(String s) => switch (s) {
        'status_changed' => ActivityEventType.statusChanged,
        'progress_updated' => ActivityEventType.progressUpdated,
        'score_set' => ActivityEventType.scoreSet,
        _ => ActivityEventType.unknown,
      };

  String get label => switch (this) {
        ActivityEventType.statusChanged => 'Status changed',
        ActivityEventType.progressUpdated => 'Progress updated',
        ActivityEventType.scoreSet => 'Score set',
        ActivityEventType.unknown => 'Activity',
      };
}

/// Mirrors backend `ActivityEventRead`:
/// `{id, user_id, anilist_id, event_type, progress?, score?,
///   created_at, anime?}`.
class ActivityEvent {
  const ActivityEvent({
    required this.id,
    required this.userId,
    required this.anilistId,
    required this.eventType,
    required this.createdAt,
    this.progress,
    this.score,
    this.anime,
  });

  final String id;
  final String userId;
  final int anilistId;
  final ActivityEventType eventType;
  final int? progress;
  final double? score;
  final DateTime createdAt;
  final AnimeSummary? anime;

  String get summary {
    final title = anime?.displayTitle ?? 'Anime #$anilistId';
    return switch (eventType) {
      ActivityEventType.statusChanged => title,
      ActivityEventType.progressUpdated =>
        progress != null ? '$title — Ep $progress' : title,
      ActivityEventType.scoreSet =>
        score != null ? '$title — ${score!.toStringAsFixed(1)}/10' : title,
      ActivityEventType.unknown => title,
    };
  }

  factory ActivityEvent.fromJson(Map<String, dynamic> json) => ActivityEvent(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        anilistId: (json['anilist_id'] as num).toInt(),
        eventType: ActivityEventType.fromApi(json['event_type'] as String? ?? ''),
        progress: (json['progress'] as num?)?.toInt(),
        score: (json['score'] as num?)?.toDouble(),
        createdAt: DateTime.parse(json['created_at'] as String),
        anime: json['anime'] == null
            ? null
            : AnimeSummary.fromJson(json['anime'] as Map<String, dynamic>),
      );
}
