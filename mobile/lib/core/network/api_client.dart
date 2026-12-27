import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../storage/token_storage.dart';

enum _RefreshResult { refreshed, unauthorized, transientError }

class ApiException implements Exception {
  ApiException({
    required this.message,
    this.statusCode,
    this.fieldErrors = const {},
  });

  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  bool get isAuthFailure => statusCode == 401 || statusCode == 403;

  bool get isTransient =>
      statusCode == null ||
      statusCode == 502 ||
      statusCode == 503 ||
      statusCode == 504;

  @override
  String toString() => message;
}

/// Dio HTTP client with:
/// - Automatic Bearer token injection
/// - Single-flight mutex JWT refresh that ONLY logs out on genuine 401/403 (never on timeout/offline/5xx!)
/// - Smart wake-up retry helper for free-tier cloud cold starts
class ApiClient {
  ApiClient({
    required this._tokenStorage,
    this.onSessionExpired,
    String? baseUrl,
  })  : dio = Dio(
          BaseOptions(
            baseUrl: baseUrl ?? AppConfig.apiBaseUrl,
            connectTimeout: const Duration(seconds: 65),
            receiveTimeout: const Duration(seconds: 65),
            sendTimeout: const Duration(seconds: 65),
            headers: const {'Content-Type': 'application/json'},
          ),
        ),
        _refreshDio = Dio(
          BaseOptions(
            baseUrl: baseUrl ?? AppConfig.apiBaseUrl,
            connectTimeout: const Duration(seconds: 65),
            receiveTimeout: const Duration(seconds: 65),
            headers: const {'Content-Type': 'application/json'},
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final isAuthEndpoint = _isPublicAuthPath(options.path);
          if (!isAuthEndpoint) {
            final accessToken = await _tokenStorage.getAccessToken();
            if (accessToken != null && accessToken.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $accessToken';
            }
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final status = error.response?.statusCode;
          final alreadyRetried = error.requestOptions.extra['retried'] == true;
          final isPublicAuth = _isPublicAuthPath(error.requestOptions.path);

          if (status == 401 && !alreadyRetried && !isPublicAuth) {
            final result = await _tryRefreshSingleFlight();
            if (result == _RefreshResult.refreshed) {
              final newAccess = await _tokenStorage.getAccessToken();
              final req = error.requestOptions;
              req.extra['retried'] = true;
              if (newAccess != null && newAccess.isNotEmpty) {
                req.headers['Authorization'] = 'Bearer $newAccess';
              }
              try {
                final response = await dio.fetch<dynamic>(req);
                handler.resolve(response);
                return;
              } on DioException catch (retryError) {
                handler.next(retryError);
                return;
              }
            } else if (result == _RefreshResult.transientError) {
              // Server woke up mid-refresh or internet blinked: do NOT wipe session!
              // Return a friendly retryable error without logging the user out.
              handler.next(
                DioException(
                  requestOptions: error.requestOptions,
                  type: DioExceptionType.connectionTimeout,
                  error: 'Server is waking up while refreshing your session',
                ),
              );
              return;
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  final TokenStorage _tokenStorage;
  final void Function()? onSessionExpired;
  final Dio dio;
  final Dio _refreshDio;
  Completer<_RefreshResult>? _refreshInFlight;

  bool _isPublicAuthPath(String path) =>
      path.contains('/api/v1/health') ||
      path.contains('/api/v1/auth/login') ||
      path.contains('/api/v1/auth/register') ||
      path.contains('/api/v1/auth/refresh') ||
      path.contains('/api/v1/auth/logout');

  Future<_RefreshResult> _tryRefreshSingleFlight() async {
    if (_refreshInFlight != null) {
      return _refreshInFlight!.future;
    }

    final completer = Completer<_RefreshResult>();
    _refreshInFlight = completer;

    try {
      final refreshToken = await _tokenStorage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        await _handleExpired();
        completer.complete(_RefreshResult.unauthorized);
        return _RefreshResult.unauthorized;
      }

      final response = await _refreshDio.post<Map<String, dynamic>>(
        '/api/v1/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      final data = response.data;
      final newAccess = data?['accessToken'] as String?;
      final newRefresh = data?['refreshToken'] as String?;

      if (newAccess == null || newRefresh == null) {
        await _handleExpired();
        completer.complete(_RefreshResult.unauthorized);
        return _RefreshResult.unauthorized;
      }

      await _tokenStorage.saveTokens(
        accessToken: newAccess,
        refreshToken: newRefresh,
      );
      completer.complete(_RefreshResult.refreshed);
      return _RefreshResult.refreshed;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      // Only expire session when the backend explicitly rejects the refresh token.
      if (status == 401 || status == 403) {
        await _handleExpired();
        completer.complete(_RefreshResult.unauthorized);
        return _RefreshResult.unauthorized;
      }
      if (kDebugMode) {
        debugPrint('[ApiClient] Transient refresh failure (status=$status, type=${e.type}) — keeping session alive.');
      }
      completer.complete(_RefreshResult.transientError);
      return _RefreshResult.transientError;
    } catch (_) {
      completer.complete(_RefreshResult.transientError);
      return _RefreshResult.transientError;
    } finally {
      _refreshInFlight = null;
    }
  }

  Future<void> _handleExpired() async {
    await _tokenStorage.clearTokens();
    onSessionExpired?.call();
  }

  /// Retries an operation automatically when a free-tier backend is waking up
  /// (502/503/504, connection error, or timeout). Stops immediately on real 4xx errors.
  Future<T> runWithWakeUpRetry<T>(
    Future<T> Function() action, {
    int maxAttempts = 3,
    bool retryOnReceiveTimeout = true,
    void Function(String message)? onStatus,
  }) async {
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        return await action();
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        final isGatewayColdStart = status == 502 || status == 503 || status == 504;
        final isConnectIssue = e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.sendTimeout;
        final isReceiveTimeout = e.type == DioExceptionType.receiveTimeout;

        final shouldRetry = attempt < maxAttempts &&
            (isGatewayColdStart || isConnectIssue || (retryOnReceiveTimeout && isReceiveTimeout));

        if (!shouldRetry) {
          throw mapError(e);
        }

        onStatus?.call(
          'Waking up server (attempt ${attempt + 1}/$maxAttempts). Please wait…',
        );
        await Future<void>.delayed(Duration(seconds: 3 * attempt));
      }
    }
    throw ApiException(message: 'Server is still waking up. Please try again in a moment.');
  }

  static ApiException mapError(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        return ApiException(
          message: 'Server is taking longer than usual to wake up. Please try again in a moment.',
        );
      }
      if (error.type == DioExceptionType.connectionError) {
        return ApiException(
          message: 'Cannot reach server. Please check your internet connection.',
        );
      }

      final data = error.response?.data;
      final status = error.response?.statusCode;
      if (kDebugMode) {
        debugPrint(
          '[ApiClient] ${error.requestOptions.method} ${error.requestOptions.uri} '
          '-> type=${error.type}, status=$status, error=${error.error}, data=$data',
        );
      }
      if (data is Map<String, dynamic>) {
        final rawFields = data['fieldErrors'];
        final fieldErrors = <String, String>{};
        if (rawFields is Map) {
          rawFields.forEach((key, value) {
            if (key != null && value != null) {
              fieldErrors[key.toString()] = value.toString();
            }
          });
        }
        final message = (data['message'] as String?) ?? 'Request failed ($status)';
        return ApiException(
          message: message,
          statusCode: status,
          fieldErrors: fieldErrors,
        );
      }
      if (status != null) {
        return ApiException(
          message: 'Request failed ($status). Please try again.',
          statusCode: status,
        );
      }
      final detail = kDebugMode && error.error != null ? ' (${error.error})' : '';
      return ApiException(
        message: 'Request failed. Please try again.$detail',
        statusCode: status,
      );
    }
    return ApiException(message: 'Something went wrong. Please try again.');
  }
}
