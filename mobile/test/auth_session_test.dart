import 'package:flutter_test/flutter_test.dart';
import 'package:room_manager/core/network/api_client.dart';
import 'package:room_manager/core/storage/token_storage.dart';
import 'package:room_manager/features/auth/data/auth_models.dart';
import 'package:room_manager/features/auth/data/auth_repository.dart';
import 'package:room_manager/features/auth/state/auth_controller.dart';

class _InMemoryTokenStorage extends TokenStorage {
  String? accessToken;
  String? refreshToken;
  String? cachedUserJson;
  bool clearCalled = false;

  @override
  Future<void> saveTokens({required String accessToken, required String refreshToken}) async {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }

  @override
  Future<String?> getAccessToken() async => accessToken;

  @override
  Future<String?> getRefreshToken() async => refreshToken;

  @override
  Future<void> clearTokens() async {
    clearCalled = true;
    accessToken = null;
    refreshToken = null;
    cachedUserJson = null;
  }

  @override
  Future<void> saveCachedUserJson(String? json) async {
    cachedUserJson = json;
  }

  @override
  Future<String?> getCachedUserJson() async => cachedUserJson;
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository({
    required super.apiClient,
    required super.tokenStorage,
    this.cachedUser,
    this.meError,
  });

  final UserProfile? cachedUser;
  final ApiException? meError;

  @override
  Future<void> warmUpServer() async {}

  @override
  Future<UserProfile?> getCachedUser() async => cachedUser;

  @override
  Future<UserProfile> me({void Function(String message)? onStatus}) async {
    if (meError != null) throw meError!;
    return cachedUser!;
  }
}

void main() {
  const sampleUser = UserProfile(
    id: 'u-1',
    name: 'Omkar',
    email: 'omkar@example.com',
    active: true,
  );

  test('stays authenticated and preserves tokens when /me times out', () async {
    final storage = _InMemoryTokenStorage()
      ..accessToken = 'valid-access'
      ..refreshToken = 'valid-refresh';
    final api = ApiClient(tokenStorage: storage);
    final repo = _FakeAuthRepository(
      apiClient: api,
      tokenStorage: storage,
      cachedUser: sampleUser,
      meError: ApiException(message: 'Server waking up', statusCode: null),
    );
    final controller = AuthController(authRepository: repo, tokenStorage: storage);

    await controller.bootstrap();
    await Future<void>.delayed(Duration.zero);

    expect(controller.status, AuthStatus.authenticated);
    expect(controller.user?.email, 'omkar@example.com');
    expect(storage.clearCalled, isFalse);
    expect(storage.refreshToken, 'valid-refresh');
  });

  test('clears tokens and logs out on genuine 401 from /me', () async {
    final storage = _InMemoryTokenStorage()
      ..accessToken = 'expired-access'
      ..refreshToken = 'revoked-refresh';
    final api = ApiClient(tokenStorage: storage);
    final repo = _FakeAuthRepository(
      apiClient: api,
      tokenStorage: storage,
      cachedUser: sampleUser,
      meError: ApiException(message: 'Unauthorized', statusCode: 401),
    );
    final controller = AuthController(authRepository: repo, tokenStorage: storage);

    await controller.bootstrap();
    await Future<void>.delayed(Duration.zero);

    expect(controller.status, AuthStatus.unauthenticated);
    expect(controller.user, isNull);
    expect(storage.clearCalled, isTrue);
  });
}
