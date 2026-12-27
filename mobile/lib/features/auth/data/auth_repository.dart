import 'dart:convert';

import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import 'auth_models.dart';

class AuthRepository {
  AuthRepository({required ApiClient apiClient, required TokenStorage tokenStorage})
      : _api = apiClient,
        _storage = tokenStorage;

  final ApiClient _api;
  final TokenStorage _storage;

  Future<AuthResult> register({
    required String name,
    required String email,
    String? phone,
    required String password,
    void Function(String message)? onStatus,
  }) async {
    final result = await _api.runWithWakeUpRetry(
      () async {
        final response = await _api.dio.post<Map<String, dynamic>>(
          '/api/v1/auth/register',
          data: {
            'name': name.trim(),
            'email': email.trim(),
            if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
            'password': password,
          },
        );
        return AuthResult.fromJson(response.data!);
      },
      // Avoid duplicate register retries if server already accepted and timed out on response.
      retryOnReceiveTimeout: false,
      onStatus: onStatus,
    );

    await _storage.saveTokens(
      accessToken: result.accessToken,
      refreshToken: result.refreshToken,
    );
    await _saveCachedUser(result.user);
    return result;
  }

  Future<AuthResult> login({
    required String email,
    required String password,
    String deviceInfo = 'RoomLedger Flutter',
    void Function(String message)? onStatus,
  }) async {
    final result = await _api.runWithWakeUpRetry(
      () async {
        final response = await _api.dio.post<Map<String, dynamic>>(
          '/api/v1/auth/login',
          data: {
            'email': email.trim(),
            'password': password,
            'deviceInfo': deviceInfo,
          },
        );
        return AuthResult.fromJson(response.data!);
      },
      retryOnReceiveTimeout: true,
      onStatus: onStatus,
    );

    await _storage.saveTokens(
      accessToken: result.accessToken,
      refreshToken: result.refreshToken,
    );
    await _saveCachedUser(result.user);
    return result;
  }

  Future<UserProfile> me({void Function(String message)? onStatus}) async {
    final user = await _api.runWithWakeUpRetry(
      () async {
        final response = await _api.dio.get<Map<String, dynamic>>('/api/v1/auth/me');
        return UserProfile.fromJson(response.data!);
      },
      retryOnReceiveTimeout: true,
      onStatus: onStatus,
    );
    await _saveCachedUser(user);
    return user;
  }

  Future<UserProfile?> getCachedUser() async {
    final raw = await _storage.getCachedUserJson();
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return UserProfile.fromJson(decoded);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> _saveCachedUser(UserProfile user) async {
    await _storage.saveCachedUserJson(jsonEncode(user.toJson()));
  }

  /// Silent wake-up ping so free-tier cloud hosting starts warming while the user signs in.
  Future<void> warmUpServer() async {
    try {
      await _api.dio.get<dynamic>('/api/v1/health');
    } catch (_) {
      // Ignore network errors during background warm-up.
    }
  }

  Future<void> logout() async {
    final refreshToken = await _storage.getRefreshToken();
    try {
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _api.dio.post<dynamic>(
          '/api/v1/auth/logout',
          data: {'refreshToken': refreshToken},
        );
      }
    } catch (_) {
      // Clear local session even if server is unreachable.
    } finally {
      await _storage.clearTokens();
      await _storage.saveLastRoomId(null);
    }
  }
}
