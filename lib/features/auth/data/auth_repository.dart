import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models/user.dart';

class AuthRepository {
  AuthRepository(this._client);

  final ApiClient _client;

  Future<AuthResponse> register({
    required String username,
    required String email,
    required String password,
    String? displayName,
  }) async {
    final res = await _client.post<Map<String, dynamic>>(
      '/api/v1/auth/register',
      data: {
        'terms_version': '2026-12-19',
        'username': username,
        'email': email,
        'password': password,
        if (displayName != null && displayName.isNotEmpty)
          'display_name': displayName,
      },
    );
    return AuthResponse.fromJson(res.data!);
  }

  /// Backend accepts `{identifier, password}` where `identifier` is either a
  /// username or email address.
  Future<AuthResponse> login({
    required String identifier,
    required String password,
  }) async {
    final res = await _client.post<Map<String, dynamic>>(
      '/api/v1/auth/login',
      data: {'identifier': identifier, 'password': password},
    );
    return AuthResponse.fromJson(res.data!);
  }

  /// Backend's logout takes no body — it revokes the caller's refresh tokens
  /// based on the current bearer token.
  Future<void> logout() async {
    await _client.post<void>('/api/v1/auth/logout');
  }

  Future<TokenPair> refresh(String refreshToken) async {
    final res = await _client.post<Map<String, dynamic>>(
      '/api/v1/auth/refresh',
      data: {'refresh_token': refreshToken},
    );
    return TokenPair.fromJson(res.data!);
  }

  Future<void> resendVerification() async {
    await _client.post<void>('/api/v1/auth/resend-verification');
  }

  Future<User> me() async {
    final res = await _client.get<Map<String, dynamic>>('/api/v1/users/me');
    return User.fromJson(res.data!);
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(apiClientProvider));
});
