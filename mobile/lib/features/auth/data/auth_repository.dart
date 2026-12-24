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
  }) async {
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/auth/register',
        data: {
          'name': name.trim(),
          'email': email.trim(),
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
          'password': password,
        },
      );
      final result = AuthResult.fromJson(response.data!);
      await _storage.saveTokens(
        accessToken: result.accessToken,
        refreshToken: result.refreshToken,
      );
      return result;
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<AuthResult> login({
    required String email,
    required String password,
    String deviceInfo = 'RoomLedger Flutter',
  }) async {
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/auth/login',
        data: {
          'email': email.trim(),
          'password': password,
          'deviceInfo': deviceInfo,
        },
      );
      final result = AuthResult.fromJson(response.data!);
      await _storage.saveTokens(
        accessToken: result.accessToken,
        refreshToken: result.refreshToken,
      );
      return result;
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<UserProfile> me() async {
    try {
      final response = await _api.dio.get<Map<String, dynamic>>('/api/v1/auth/me');
      return UserProfile.fromJson(response.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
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
