import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:latinterritory/core/config/app_config.dart';
import 'package:latinterritory/core/constants/api_endpoints.dart';
import 'package:latinterritory/core/storage/secure_storage.dart';

/// Dio interceptor that handles JWT authentication.
///
/// 1. Attaches `Authorization: Bearer <token>` to every request.
/// 2. On 401, attempts token refresh with rotation.
/// 3. If the backend rejects the refresh token, triggers logout via
///    [onForceLogout]. A network or server failure keeps the session.
///
/// Uses a separate [Dio] instance for refresh calls to avoid
/// interceptor loops. Retries go through the main [Dio] so the
/// full interceptor chain (including this one) attaches the
/// refreshed token the same way it does for any normal request.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required SecureStorageService storage,
    required Dio mainDio,
    required Dio refreshDio,
    required VoidCallback onForceLogout,
  })  : _storage = storage,
        _mainDio = mainDio,
        _refreshDio = refreshDio,
        _onForceLogout = onForceLogout;

  final SecureStorageService _storage;
  final Dio _mainDio;
  final Dio _refreshDio;
  final VoidCallback _onForceLogout;

  /// Extra key used to mark a request as a post-refresh retry,
  /// preventing infinite 401→refresh→retry loops.
  static const _retryFlag = '_authRetry';

  /// Mutex to prevent multiple simultaneous refresh attempts.
  Future<_RefreshResult>? _refreshInFlight;

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (_isPublicEndpoint(options.path)) {
      return handler.next(options);
    }

    final isExpired = await _storage.isTokenExpired(
      buffer: AppConfig.tokenRefreshBuffer,
    );
    if (isExpired) {
      await _attemptRefresh();
    }

    final token = await _storage.getAccessToken();
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final isRetry = err.requestOptions.extra[_retryFlag] == true;

    // Don't handle non-401, auth endpoints, or already-retried requests.
    if (err.response?.statusCode != 401 ||
        _isAuthEndpoint(err.requestOptions.path) ||
        isRetry) {
      return handler.next(err);
    }

    final result = await _attemptRefresh();
    switch (result.outcome) {
      case _RefreshOutcome.refreshed:
        break;
      case _RefreshOutcome.rejected:
        _onForceLogout();
        return handler.next(err);
      case _RefreshOutcome.unavailable:
        // Report why the refresh failed, not "session expired".
        return handler.next(
          result.error?.copyWith(requestOptions: err.requestOptions) ?? err,
        );
    }

    // Retry through the MAIN Dio so the full interceptor chain
    // (including this onRequest) attaches the fresh token.
    try {
      final original = err.requestOptions;
      final response = await _mainDio.request(
        original.path,
        data: original.data,
        queryParameters: original.queryParameters,
        options: Options(
          method: original.method,
          responseType: original.responseType,
          extra: {_retryFlag: true},
        ),
      );
      return handler.resolve(response);
    } on DioException catch (retryError) {
      return handler.next(retryError);
    }
  }

  /// Attempts to refresh the access token.
  ///
  /// Concurrent callers share one refresh call: the backend rotates refresh
  /// tokens and treats a reused one as stolen.
  Future<_RefreshResult> _attemptRefresh() {
    return _refreshInFlight ??=
        _refresh().whenComplete(() => _refreshInFlight = null);
  }

  Future<_RefreshResult> _refresh() async {
    try {
      final refreshToken = await _storage.getRefreshToken();
      if (refreshToken == null) {
        return (outcome: _RefreshOutcome.rejected, error: null);
      }

      final response = await _refreshDio.post(
        ApiEndpoints.mobileRefresh,
        data: {'refreshToken': refreshToken},
      );
      final data = response.data as Map<String, dynamic>;
      await _storage.saveTokens(
        accessToken: data['accessToken'] as String,
        refreshToken: data['refreshToken'] as String,
      );
      return (outcome: _RefreshOutcome.refreshed, error: null);
    } on DioException catch (e) {
      // Only these mean the session is over (invalid token, banned account).
      final status = e.response?.statusCode;
      final rejected = status == 401 || status == 403;
      return (
        outcome:
            rejected ? _RefreshOutcome.rejected : _RefreshOutcome.unavailable,
        error: e,
      );
    } catch (_) {
      return (outcome: _RefreshOutcome.unavailable, error: null);
    }
  }

  /// Endpoints that don't require auth headers.
  bool _isPublicEndpoint(String path) {
    return path == ApiEndpoints.mobileLogin ||
        path == ApiEndpoints.mobileRefresh ||
        path == ApiEndpoints.mobileGoogle ||
        path == ApiEndpoints.mobileApple ||
        path == ApiEndpoints.register ||
        path == ApiEndpoints.forgotPassword ||
        path == ApiEndpoints.resetPassword ||
        path == ApiEndpoints.weather ||
        path == ApiEndpoints.exchangeRates ||
        path == ApiEndpoints.foundersCount;
  }

  /// Sign-in endpoints — a 401 means bad credentials, not an expired token.
  bool _isAuthEndpoint(String path) {
    return path == ApiEndpoints.mobileLogin ||
        path == ApiEndpoints.mobileRefresh ||
        path == ApiEndpoints.mobileGoogle ||
        path == ApiEndpoints.mobileApple;
  }
}

enum _RefreshOutcome { refreshed, rejected, unavailable }

typedef _RefreshResult = ({_RefreshOutcome outcome, DioException? error});
