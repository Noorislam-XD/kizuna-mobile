import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../auth/domain/models/user.dart';

/// Mirrors backend `UserStats`:
/// `{watching, completed, planning, paused, dropped,
///   total_episodes_watched, average_score?,
///   follower_count, following_count, achievement_count}`.
class ProfileStats {
  const ProfileStats({
    required this.watching,
    required this.completed,
    required this.planning,
    required this.paused,
    required this.dropped,
    required this.totalEpisodesWatched,
    required this.followerCount,
    required this.followingCount,
    required this.achievementCount,
    this.averageScore,
    this.postCount = 0,
    this.followerAvatars = const [],
  });

  final int watching;
  final int completed;
  final int planning;
  final int paused;
  final int dropped;
  final int totalEpisodesWatched;
  final double? averageScore;
  final int followerCount;
  final int followingCount;
  final int achievementCount;
  final int postCount;
  final List<String> followerAvatars;

  factory ProfileStats.fromJson(Map<String, dynamic> json) => ProfileStats(
    watching: (json['watching'] as num?)?.toInt() ?? 0,
    completed: (json['completed'] as num?)?.toInt() ?? 0,
    planning: (json['planning'] as num?)?.toInt() ?? 0,
    paused: (json['paused'] as num?)?.toInt() ?? 0,
    dropped: (json['dropped'] as num?)?.toInt() ?? 0,
    totalEpisodesWatched:
        (json['total_episodes_watched'] as num?)?.toInt() ?? 0,
    averageScore: (json['average_score'] as num?)?.toDouble(),
    followerCount: (json['follower_count'] as num?)?.toInt() ?? 0,
    followingCount: (json['following_count'] as num?)?.toInt() ?? 0,
    achievementCount: (json['achievement_count'] as num?)?.toInt() ?? 0,
    postCount: (json['post_count'] as num?)?.toInt() ?? 0,
    followerAvatars:
        (json['follower_avatars'] as List<dynamic>?)
            ?.map((e) => e as String)
            .toList() ??
        const [],
  );
}

class ProfileRepository {
  ProfileRepository(this._client);

  final ApiClient _client;

  Future<ProfileStats> myStats() async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/users/me/stats',
    );
    return ProfileStats.fromJson(res.data!);
  }

  Future<ProfileStats> userStats(String username) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/users/$username/stats',
    );
    return ProfileStats.fromJson(res.data!);
  }

  Future<User> updateMe({
    String? displayName,
    String? bio,
    String? avatarUrl,
    String? avatarData,
    bool removeAvatar = false,
    String? bannerUrl,
  }) async {
    final res = await _client.patch<Map<String, dynamic>>(
      '/api/v1/users/me',
      data: {
        if (displayName != null) 'display_name': displayName,
        if (bio != null) 'bio': bio,
        if (avatarData != null) 'avatar_data': avatarData,
        if (removeAvatar || avatarUrl != null)
          'avatar_url': removeAvatar ? null : avatarUrl,
        if (bannerUrl != null) 'banner_url': bannerUrl,
      },
    );
    return User.fromJson(res.data!);
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(ref.watch(apiClientProvider));
});

final myStatsProvider = FutureProvider.autoDispose<ProfileStats>((ref) {
  return ref.read(profileRepositoryProvider).myStats();
});
