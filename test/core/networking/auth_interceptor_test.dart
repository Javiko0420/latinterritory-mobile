import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latinterritory/core/constants/api_endpoints.dart';
import 'package:latinterritory/core/networking/api_exceptions.dart';
import 'package:latinterritory/core/networking/auth_interceptor.dart';
import 'package:latinterritory/core/networking/error_interceptor.dart';
import 'package:latinterritory/core/storage/secure_storage.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_http_adapter.dart';

class _MockStorage extends Mock implements SecureStorageService {}

void main() {
  late _MockStorage storage;
  late String accessToken;
  late int logouts;

  setUp(() {
    storage = _MockStorage();
    accessToken = 'expired';
    logouts = 0;
    when(() => storage.isTokenExpired(buffer: any(named: 'buffer')))
        .thenAnswer((_) async => false);
    when(() => storage.getAccessToken()).thenAnswer((_) async => accessToken);
    when(() => storage.getRefreshToken()).thenAnswer((_) async => 'refresh');
    when(() => storage.saveTokens(
          accessToken: any(named: 'accessToken'),
          refreshToken: any(named: 'refreshToken'),
        )).thenAnswer((call) async {
      accessToken = call.namedArguments[#accessToken] as String;
    });
  });
  setUpAll(() => registerFallbackValue(Duration.zero));

  /// API that rejects the expired token; [onRefresh] answers the refresh call.
  Dio buildClient(ResponseBody Function(RequestOptions) onRefresh) {
    final refreshDio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = FakeHttpAdapter(onRefresh);
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = FakeHttpAdapter(
        (o) => o.headers['Authorization'] == 'Bearer fresh'
            ? jsonBody(200, {'ok': true})
            : jsonBody(401, {'error': 'No autorizado'}),
      );
    dio.interceptors.addAll([
      AuthInterceptor(
        storage: storage,
        mainDio: dio,
        refreshDio: refreshDio,
        onForceLogout: () => logouts++,
      ),
      ErrorInterceptor(),
    ]);
    return dio;
  }

  ResponseBody refreshed(RequestOptions _) =>
      jsonBody(200, {'accessToken': 'fresh', 'refreshToken': 'refresh-2'});

  Future<Object?> errorOf(Future<Response<dynamic>> request) async {
    try {
      await request;
    } on DioException catch (e) {
      return e.error;
    }
    return null;
  }

  test('refreshes an expired token and retries the request', () async {
    final response = await buildClient(refreshed).get('/api/users/me');

    expect(response.statusCode, 200);
    expect(logouts, 0);
  });

  test('changing the password refreshes an expired token too', () async {
    final response =
        await buildClient(refreshed).post(ApiEndpoints.changePassword);

    expect(response.statusCode, 200);
  });

  for (final status in [401, 403]) {
    test('logs out when the refresh token is rejected with $status', () async {
      final dio = buildClient((_) => jsonBody(status, {'error': 'NO'}));

      expect(await errorOf(dio.get('/api/users/me')),
          isA<UnauthorizedException>());
      expect(logouts, 1);
    });
  }

  test('logs out when there is no refresh token', () async {
    when(() => storage.getRefreshToken()).thenAnswer((_) async => null);

    await errorOf(buildClient(refreshed).get('/api/users/me'));

    expect(logouts, 1);
  });

  test('keeps the session when the refresh fails with a server error',
      () async {
    final dio = buildClient((_) => jsonBody(500, {'error': 'SERVER_ERROR'}));

    expect(await errorOf(dio.get('/api/users/me')), isA<ServerException>());
    expect(logouts, 0);
  });

  test('keeps the session when the refresh has no connection', () async {
    final dio = buildClient(
      (o) => throw DioException.connectionError(
        requestOptions: o,
        reason: 'offline',
      ),
    );

    expect(await errorOf(dio.get('/api/users/me')), isA<NetworkException>());
    expect(logouts, 0);
  });

  test('a rejected Apple sign-in does not trigger a refresh or logout',
      () async {
    await errorOf(buildClient(refreshed).post(ApiEndpoints.mobileApple));

    verifyNever(() => storage.getRefreshToken());
    expect(logouts, 0);
  });
}
