import 'dart:typed_data';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kizuna/core/api/api_client.dart';
import 'package:kizuna/core/api/api_exception.dart';
import 'package:kizuna/features/auth/presentation/controllers/auth_controller.dart';

class _FakeServer implements HttpClientAdapter {
  int renewals = 0;
  int status = 200;
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    ResponseBody response(int code, Map<String, dynamic> data) =>
        ResponseBody.fromString(
          jsonEncode(data),
          code,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
    if (options.path.endsWith('/refresh')) {
      renewals++;
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return response(status, {
        'access_token': 'new',
        'refresh_token': 'rotated',
      });
    }
    if (options.headers['Authorization'] == 'Bearer new') {
      return response(200, {'ok': true});
    }
    return response(401, {});
  }
}

void main() {
  late ProviderContainer container;
  late ApiClient api;
  late _FakeServer server;
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    container = ProviderContainer();
    addTearDown(container.dispose);
    api = container.read(apiClientProvider);
    server = _FakeServer();
    api.dio.httpClientAdapter = server;
    await api.tokens.save(accessToken: 'old', refreshToken: 'previous');
  });
  test(
    'Home requests share a single renewal and each receives its response',
    () async {
      final results = await Future.wait([
        for (int i = 0; i < 5; i++) api.get<Map<String, dynamic>>('/home/$i'),
      ]);
      expect(results.every((r) => r.data?['ok'] == true), isTrue);
      expect(server.renewals, 1);
      expect(await api.tokens.readRefreshToken(), 'rotated');
    },
  );
  test('A failed login never starts a token refresh', () async {
    await expectLater(
      api.post<dynamic>('/api/v1/auth/login'),
      throwsA(isA<ApiException>()),
    );
    expect(server.renewals, 0);
  });
  test('A temporary outage on startup keeps the session for a retry', () async {
    server.status = 502;
    expect(await container.read(authControllerProvider.future), isNull);
    expect(await api.tokens.readRefreshToken(), 'previous');
    server.status = 200;
    expect((await api.get<dynamic>('/home')).statusCode, 200);
  });
  test(
    'A rejected refresh signs out once and ends all pending requests',
    () async {
      server.status = 401;
      await Future.wait([
        for (int i = 0; i < 4; i++)
          expectLater(
            api.get<dynamic>('/home/$i'),
            throwsA(isA<ApiException>()),
          ),
      ]);
      expect(server.renewals, 1);
      expect(await api.tokens.readAccessToken(), isNull);
      expect(container.read(sessionExpiredProvider), 1);
    },
  );
}
