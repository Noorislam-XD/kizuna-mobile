import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models/achievement.dart';

class AchievementRepository {
  AchievementRepository(this._client);

  final ApiClient _client;

  /// Backend returns a bare JSON array (not a Page envelope).
  Future<List<UserAchievement>> myAchievements() async {
    final res = await _client.get<List<dynamic>>('/api/v1/achievements/me');
    return _parseList(res.data, UserAchievement.fromJson);
  }

  Future<List<Achievement>> catalog() async {
    final res = await _client.get<List<dynamic>>('/api/v1/achievements/');
    return _parseList(res.data, Achievement.fromJson);
  }

  Future<List<AchievementProgress>> myProgress() async {
    final res =
        await _client.get<List<dynamic>>('/api/v1/achievements/me/progress');
    return _parseList(res.data, AchievementProgress.fromJson);
  }

  Future<List<UserAchievement>> userAchievements(String username) async {
    final res = await _client
        .get<List<dynamic>>('/api/v1/achievements/by-user/$username');
    return _parseList(res.data, UserAchievement.fromJson);
  }

  Future<List<UserAchievement>> evaluateNow() async {
    final res =
        await _client.post<List<dynamic>>('/api/v1/achievements/me/evaluate');
    return _parseList(res.data, UserAchievement.fromJson);
  }
}

List<T> _parseList<T>(
  List<dynamic>? data,
  T Function(Map<String, dynamic>) parse,
) {
  if (data == null) return const [];
  return data
      .cast<Map<String, dynamic>>()
      .map(parse)
      .toList(growable: false);
}

final achievementRepositoryProvider = Provider<AchievementRepository>((ref) {
  return AchievementRepository(ref.watch(apiClientProvider));
});

final myAchievementsProvider =
    FutureProvider.autoDispose<List<UserAchievement>>((ref) {
  return ref.read(achievementRepositoryProvider).myAchievements();
});

final achievementCatalogProvider =
    FutureProvider.autoDispose<List<Achievement>>((ref) {
  return ref.read(achievementRepositoryProvider).catalog();
});

final myAchievementProgressProvider =
    FutureProvider.autoDispose<List<AchievementProgress>>((ref) {
  return ref.read(achievementRepositoryProvider).myProgress();
});
