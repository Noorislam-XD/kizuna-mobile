import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/pagination.dart';
import '../../auth/domain/models/user.dart';

class UserRepository {
  UserRepository(this._client);

  final ApiClient _client;

  /// `GET /api/v1/users/?query=…` → `Page[UserPublic]`.
  Future<Page<User>> search(
    String query, {
    int limit = 20,
    int offset = 0,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/users/',
      query: {'query': query.trim(), 'limit': limit, 'offset': offset},
    );
    return Page.fromJson(res.data!, User.fromJson);
  }

  /// `GET /api/v1/users/{username}` → `UserPublic`.
  Future<User> getProfile(String username) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/users/$username',
    );
    return User.fromJson(res.data!);
  }

  /// `GET /api/v1/users/{username}/is-following` → `{is_following: bool}`.
  Future<bool> isFollowing(String username) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/users/$username/is-following',
    );
    return res.data?['is_following'] as bool? ?? false;
  }

  /// `POST /api/v1/users/{username}/follow`.
  Future<void> follow(String username) async {
    await _client.post<void>('/api/v1/users/$username/follow');
  }

  /// `DELETE /api/v1/users/{username}/follow`.
  Future<void> unfollow(String username) async {
    await _client.delete<void>('/api/v1/users/$username/follow');
  }

  /// `GET /api/v1/users/{username}/followers` → `List[UserPublic]`.
  Future<List<User>> followers(String username) async {
    final res = await _client.get<List<dynamic>>(
      '/api/v1/users/$username/followers',
    );
    return res.data!
        .map((e) => User.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// `GET /api/v1/users/{username}/following` → `List[UserPublic]`.
  Future<List<User>> following(String username) async {
    final res = await _client.get<List<dynamic>>(
      '/api/v1/users/$username/following',
    );
    return res.data!
        .map((e) => User.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// `GET /api/v1/users/me/mutuals` → people who mutually follow the current user.
  Future<List<User>> myMutuals({int limit = 50}) async {
    final res = await _client.get<List<dynamic>>(
      '/api/v1/users/me/mutuals',
      query: {'limit': limit},
    );
    return (res.data ?? const [])
        .cast<Map<String, dynamic>>()
        .map(User.fromJson)
        .toList(growable: false);
  }

  /// `GET /api/v1/users/{username}/mutuals` → mutual followers for a public profile.
  Future<List<User>> mutuals(String username, {int limit = 50}) async {
    final res = await _client.get<List<dynamic>>(
      '/api/v1/users/$username/mutuals',
      query: {'limit': limit},
    );
    return (res.data ?? const [])
        .cast<Map<String, dynamic>>()
        .map(User.fromJson)
        .toList(growable: false);
  }

  /// `GET /api/v1/users/suggested` → people who follow me but I don't follow back.
  Future<List<User>> suggested({int limit = 20}) async {
    final res = await _client.get<List<dynamic>>(
      '/api/v1/users/suggested',
      query: {'limit': limit},
    );
    return (res.data ?? const [])
        .cast<Map<String, dynamic>>()
        .map(User.fromJson)
        .toList(growable: false);
  }

  /// `PATCH /api/v1/users/me` — partial update of the current user's profile.
  Future<User> updateMe({
    String? displayName,
    String? bio,
    String? avatarUrl,
    String? bannerUrl,
    List<int>? showcaseAnimeIds,
    List<String>? showcaseAchievementIds,
  }) async {
    final body = <String, dynamic>{
      if (displayName != null) 'display_name': displayName,
      if (bio != null) 'bio': bio,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
      if (bannerUrl != null) 'banner_url': bannerUrl,
      if (showcaseAnimeIds != null) 'showcase_anime_ids': showcaseAnimeIds,
      if (showcaseAchievementIds != null)
        'showcase_achievement_ids': showcaseAchievementIds,
    };
    final res = await _client.patch<Map<String, dynamic>>(
      '/api/v1/users/me',
      data: body,
    );
    return User.fromJson(res.data!);
  }

  /// `DELETE /api/v1/users/me` — permanently deactivate (delete) the current user's account.
  /// Required by Google Play Store data deletion policy.
  Future<void> deleteAccount(String password) async {
    await _client.delete<void>(
      '/api/v1/users/me',
      data: {'password': password},
    );
  }
}

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository(ref.watch(apiClientProvider));
});
