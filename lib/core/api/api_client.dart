import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import '../storage/token_storage.dart';
import 'api_exception.dart';

/// Centralized Dio client with token refresh and uniform error mapping.
class ApiClient {
  ApiClient({required this.dio, required this.tokens});

  final Dio dio;
  final TokenStorage tokens;

  Future<Response<T>> _wrap<T>(Future<Response<T>> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      if (e.response != null) {
        throw ApiException.fromResponse(
          e.response!.statusCode ?? 0,
          e.response!.data,
        );
      }
      throw ApiException(
        statusCode: 0,
        code: 'network_error',
        message: e.message ?? 'Network error',
      );
    }
  }

  Future<Response<T>> get<T>(String path, {Map<String, dynamic>? query}) =>
      _wrap(() => dio.get<T>(path, queryParameters: query));

  Future<Response<T>> post<T>(String path, {Object? data}) =>
      _wrap(() => dio.post<T>(path, data: data));

  Future<Response<T>> patch<T>(String path, {Object? data}) =>
      _wrap(() => dio.patch<T>(path, data: data));

  Future<Response<T>> delete<T>(String path, {Object? data}) =>
      _wrap(() => dio.delete<T>(path, data: data));
}

/// Interceptor: attach access token, refresh transparently on 401.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this.dio,
    required this.tokens,
    required this.onLogout,
  });

  final Dio dio;
  final TokenStorage tokens;
  final Future<void> Function() onLogout;

  Future<String?>? _refreshing;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra['skipAuth'] != true &&
        !const {
          '/api/v1/auth/login',
          '/api/v1/auth/register',
          '/api/v1/auth/refresh',
        }.contains(options.path)) {
      final token = await tokens.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  Future<String?> _renew(String access) async {
    final refresh = await tokens.readRefreshToken();
    if (refresh == null || refresh.isEmpty) {
      if (await tokens.readAccessToken() == access) await onLogout();
      return null;
    }
    try {
      final result = await dio.post<Map<String, dynamic>>(
        '/api/v1/auth/refresh',
        data: {'refresh_token': refresh},
        options: Options(extra: {'skipAuth': true}),
      );
      final next = result.data?['access_token'];
      final rotated = result.data?['refresh_token'];
      if (next is! String ||
          next.isEmpty ||
          rotated is! String ||
          rotated.isEmpty) {
        throw DioException(
          requestOptions: result.requestOptions,
          message: 'Invalid refresh response',
        );
      }
      if (await tokens.readAccessToken() != access) return null;
      _rotatedFrom = access;
      _rotatedTo = next;
      await tokens.save(accessToken: next, refreshToken: rotated);
      return next;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
        if (await tokens.readAccessToken() == access) await onLogout();
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final header = request.headers['Authorization'];
    if (err.response?.statusCode != 401 ||
        request.extra['skipAuth'] == true ||
        request.extra['retried'] == true ||
        header is! String ||
        !header.startsWith('Bearer ')) {
      return handler.next(err);
    }
    try {
      final access = header.substring(7);
      final current = await tokens.readAccessToken();
      if (current == null) return handler.next(err);
      String? token;
      if (current == access) {
        final pending = _refreshing ??= _renew(access);
        try {
          token = await pending;
        } finally {
          if (identical(_refreshing, pending)) _refreshing = null;
        }
      } else {
        // An earlier request may have already rotated the same session.
        if (_rotatedFrom != access || _rotatedTo != current) {
          return handler.next(err);
        }
        token = current;
      }
      if (token == null) return handler.next(err);
      _rotatedFrom = access;
      _rotatedTo = token;
      if (await tokens.readAccessToken() != token) return handler.next(err);
      final retry = await dio.fetch<dynamic>(
        request.copyWith(
          headers: {...request.headers, 'Authorization': 'Bearer $token'},
          extra: {...request.extra, 'retried': true, 'skipAuth': true},
        ),
      );
      handler.resolve(retry);
    } on DioException catch (e) {
      handler.next(e);
    } catch (e) {
      handler.next(DioException(requestOptions: request, error: e));
    }
  }

  String? _rotatedFrom;
  String? _rotatedTo;
}

final sessionExpiredProvider = StateProvider<int>((ref) => 0);

final apiClientProvider = Provider<ApiClient>((ref) {
  final tokens = ref.watch(tokenStorageProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 75),
      receiveTimeout: const Duration(seconds: 75),
      contentType: 'application/json',
      responseType: ResponseType.json,
    ),
  );
  dio.interceptors.add(
    AuthInterceptor(
      dio: dio,
      tokens: tokens,
      onLogout: () async {
        await tokens.clear();
        ref.read(sessionExpiredProvider.notifier).state++;
      },
    ),
  );
  return ApiClient(dio: dio, tokens: tokens);
});
