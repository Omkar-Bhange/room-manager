import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../storage/token_storage.dart';

class ApiException implements Exception {
  ApiException({
    required this.message,
    this.statusCode,
    this.fieldErrors = const {},
  });

  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  @override
  String toString() => message;
}

/// Dio HTTP client with automatic Bearer token injection and single-flight JWT refresh.
class ApiClient {
  ApiClient({
    required this._tokenStorage,
    this.onSessionExpired,
    String? baseUrl,
  })  : dio = Dio(
          BaseOptions(
            baseUrl: baseUrl ?? AppConfig.apiBaseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 20),
            headers: const {'Content-Type': 'application/json'},
          ),
        ),
        _refreshDio = Dio(
          BaseOptions(
            baseUrl: baseUrl ?? AppConfig.apiBaseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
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
            final refreshed = await _tryRefreshSingleFlight();
            if (refreshed) {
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
  Completer<bool>? _refreshInFlight;

  bool _isPublicAuthPath(String path) =>
      path.contains('/api/v1/auth/login') ||
      path.contains('/api/v1/auth/register') ||
      path.contains('/api/v1/auth/refresh') ||
      path.contains('/api/v1/auth/logout');

  Future<bool> _tryRefreshSingleFlight() async {
    if (_refreshInFlight != null) {
      return _refreshInFlight!.future;
    }

    final completer = Completer<bool>();
    _refreshInFlight = completer;

    try {
      final refreshToken = await _tokenStorage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        await _handleExpired();
        completer.complete(false);
        return false;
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
        completer.complete(false);
        return false;
      }

      await _tokenStorage.saveTokens(
        accessToken: newAccess,
        refreshToken: newRefresh,
      );
      completer.complete(true);
      return true;
    } catch (_) {
      await _handleExpired();
      completer.complete(false);
      return false;
    } finally {
      _refreshInFlight = null;
    }
  }

  Future<void> _handleExpired() async {
    await _tokenStorage.clearTokens();
    onSessionExpired?.call();
  }

  static ApiException mapError(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        return ApiException(message: 'Connection timed out. Please check your server and internet.');
      }
      if (error.type == DioExceptionType.connectionError) {
        return ApiException(
          message: 'Cannot reach server at ${AppConfig.apiBaseUrl}. Make sure Spring Boot is running.',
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
