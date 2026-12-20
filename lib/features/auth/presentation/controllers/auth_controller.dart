import '../../../../core/api/api_client.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/storage/token_storage.dart';
import '../../data/auth_repository.dart';
import '../../domain/models/user.dart';

/// Holds the currently authenticated user, or null when logged out.
/// Pages listen to this via Riverpod; the router uses it to gate routes.
class AuthController extends AsyncNotifier<User?> {
  @override
  Future<User?> build() async {
    ref.listen(sessionExpiredProvider, (_, _) => state = const AsyncData(null));
    final tokens = ref.read(tokenStorageProvider);
    final access = await tokens.readAccessToken();
    if (access == null || access.isEmpty) return null;
    final cached = await _readCachedUser(tokens);
    if (cached != null) {
      unawaited(refresh());
      return cached;
    }
    try {
      final user = await ref.read(authRepositoryProvider).me();
      await _cacheUser(user);
      return user;
    } on ApiException {
      // The interceptor clears credentials only on a rejected refresh.
      return null;
    }
  }

  /// Sign in with either a username or an email address.
  Future<void> login({
    required String identifier,
    required String password,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final res = await ref
          .read(authRepositoryProvider)
          .login(identifier: identifier, password: password);
      await ref
          .read(tokenStorageProvider)
          .save(accessToken: res.accessToken, refreshToken: res.refreshToken);
      await _cacheUser(res.user);
      return res.user;
    });
  }

  Future<void> register({
    required String username,
    required String email,
    required String password,
    String? displayName,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final res = await ref
          .read(authRepositoryProvider)
          .register(
            username: username,
            email: email,
            password: password,
            displayName: displayName,
          );
      await ref
          .read(tokenStorageProvider)
          .save(accessToken: res.accessToken, refreshToken: res.refreshToken);
      await _cacheUser(res.user);
      return res.user;
    });
  }

  /// Update the in-memory user after a profile edit, without hitting /me again.
  Future<void> refreshFromUser(User updated) async {
    await _cacheUser(updated);
    state = AsyncData(updated);
  }

  /// Re-fetch the current user from /auth/me and update state.
  Future<void> refresh() async {
    final tokens = ref.read(tokenStorageProvider);
    try {
      final user = await ref.read(authRepositoryProvider).me();
      if (await tokens.readAccessToken() == null ||
          (state.hasValue && state.valueOrNull?.id != user.id)) {
        return;
      }
      await _cacheUser(user);
      state = AsyncData(user);
    } catch (_) {}
  }

  Future<void> logout() async {
    final tokens = ref.read(tokenStorageProvider);
    try {
      await ref.read(authRepositoryProvider).logout();
    } on ApiException {
      // Best-effort: still clear local tokens below.
    }
    await tokens.clear();
    state = const AsyncData(null);
  }

  Future<User?> _readCachedUser(TokenStorage tokens) async {
    final raw = await tokens.readCachedUser();
    if (raw == null || raw.isEmpty) return null;
    try {
      return User.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> _cacheUser(User user) {
    return ref
        .read(tokenStorageProvider)
        .saveCachedUser(jsonEncode(user.toJson()));
  }
}

final authControllerProvider = AsyncNotifierProvider<AuthController, User?>(
  AuthController.new,
);
