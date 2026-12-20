import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/pagination.dart';
import '../domain/models/activity_event.dart';

class ActivityRepository {
  ActivityRepository(this._client);

  final ApiClient _client;

  /// My own activity — `GET /api/v1/activity/me` → `Page[ActivityEventRead]`.
  Future<Page<ActivityEvent>> myActivity({
    int limit = 30,
    int offset = 0,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/activity/me',
      query: {'limit': limit, 'offset': offset},
    );
    return Page.fromJson(res.data!, ActivityEvent.fromJson);
  }

  /// Activity from people I follow — `GET /api/v1/activity/feed`
  /// → bare `List[ActivityEventRead]`.
  Future<List<ActivityEvent>> followingFeed({
    int limit = 30,
    int offset = 0,
  }) async {
    final res = await _client.get<List<dynamic>>(
      '/api/v1/activity/feed',
      query: {'limit': limit, 'offset': offset},
    );
    return (res.data ?? const [])
        .cast<Map<String, dynamic>>()
        .map(ActivityEvent.fromJson)
        .toList(growable: false);
  }

  /// A specific user's activity — `GET /api/v1/activity/by-user/{username}`
  /// → `Page[ActivityEventRead]`.
  Future<Page<ActivityEvent>> userActivity(
    String username, {
    int limit = 30,
    int offset = 0,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/activity/by-user/$username',
      query: {'limit': limit, 'offset': offset},
    );
    return Page.fromJson(res.data!, ActivityEvent.fromJson);
  }
}

final activityRepositoryProvider = Provider<ActivityRepository>((ref) {
  return ActivityRepository(ref.watch(apiClientProvider));
});

/// My own activity, first page — used by the Activity tab on the profile.
final myActivityProvider =
    FutureProvider.autoDispose<List<ActivityEvent>>((ref) async {
  final page = await ref.read(activityRepositoryProvider).myActivity();
  return page.items;
});

/// Feed of activity from people I follow.
final activityFeedProvider =
    FutureProvider.autoDispose<List<ActivityEvent>>((ref) async {
  return ref.read(activityRepositoryProvider).followingFeed();
});

/// A specific user's recent activity — used on public profiles.
final userActivityProvider =
    FutureProvider.autoDispose.family<List<ActivityEvent>, String>(
        (ref, username) async {
  final page = await ref
      .read(activityRepositoryProvider)
      .userActivity(username, limit: 10);
  return page.items;
});
