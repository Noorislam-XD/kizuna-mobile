/// Mirrors backend `AchievementRead`:
/// `{id, code, name, description, icon_url?, tier, points}`.
class Achievement {
  const Achievement({
    required this.id,
    required this.code,
    required this.name,
    required this.description,
    required this.tier,
    required this.points,
    this.iconUrl,
  });

  final String id;
  final String code;
  final String name;
  final String description;
  final String tier;
  final int points;
  final String? iconUrl;

  factory Achievement.fromJson(Map<String, dynamic> json) => Achievement(
        id: json['id'] as String,
        code: json['code'] as String,
        name: json['name'] as String,
        description: json['description'] as String,
        tier: json['tier'] as String? ?? 'bronze',
        points: (json['points'] as num?)?.toInt() ?? 0,
        iconUrl: json['icon_url'] as String?,
      );
}

/// Mirrors backend `UserAchievementRead`:
/// `{id, user_id, achievement, awarded_at}`.
class UserAchievement {
  const UserAchievement({
    required this.id,
    required this.userId,
    required this.achievement,
    required this.awardedAt,
  });

  final String id;
  final String userId;
  final Achievement achievement;
  final DateTime awardedAt;

  factory UserAchievement.fromJson(Map<String, dynamic> json) => UserAchievement(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        achievement: Achievement.fromJson(
          json['achievement'] as Map<String, dynamic>,
        ),
        awardedAt: DateTime.parse(json['awarded_at'] as String),
      );
}

/// Mirrors backend `AchievementProgress`.
class AchievementProgress {
  const AchievementProgress({
    required this.achievement,
    required this.awarded,
    required this.progress,
    required this.currentValue,
    required this.targetValue,
  });

  final Achievement achievement;
  final bool awarded;
  final double progress;
  final int currentValue;
  final int targetValue;

  factory AchievementProgress.fromJson(Map<String, dynamic> json) =>
      AchievementProgress(
        achievement: Achievement.fromJson(
          json['achievement'] as Map<String, dynamic>,
        ),
        awarded: json['awarded'] as bool? ?? false,
        progress: (json['progress'] as num?)?.toDouble() ?? 0,
        currentValue: (json['current_value'] as num?)?.toInt() ?? 0,
        targetValue: (json['target_value'] as num?)?.toInt() ?? 0,
      );
}
