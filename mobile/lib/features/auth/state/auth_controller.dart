import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../data/auth_models.dart';
import '../data/auth_repository.dart';

enum AuthStatus { checking, unauthenticated, authenticated }

class AuthController extends ChangeNotifier {
  AuthController({
    required AuthRepository authRepository,
    required TokenStorage tokenStorage,
  })  : _authRepo = authRepository,
        _storage = tokenStorage;

  final AuthRepository _authRepo;
  final TokenStorage _storage;

  AuthStatus _status = AuthStatus.checking;
  UserProfile? _user;
  bool _isBusy = false;
  String? _error;

  AuthStatus get status => _status;
  UserProfile? get user => _user;
  bool get isBusy => _isBusy;
  String? get error => _error;

  Future<void> bootstrap() async {
    _status = AuthStatus.checking;
    notifyListeners();

    final access = await _storage.getAccessToken();
    final refresh = await _storage.getRefreshToken();
    if ((access == null || access.isEmpty) && (refresh == null || refresh.isEmpty)) {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    try {
      _user = await _authRepo.me();
      _status = AuthStatus.authenticated;
    } on ApiException {
      await _storage.clearTokens();
      _user = null;
      _status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<bool> login({required String email, required String password}) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _authRepo.login(email: email, password: password);
      _user = res.user;
      _status = AuthStatus.authenticated;
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    String? phone,
    required String password,
  }) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _authRepo.register(
        name: name,
        email: email,
        phone: phone,
        password: password,
      );
      _user = res.user;
      _status = AuthStatus.authenticated;
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _isBusy = true;
    notifyListeners();
    await _authRepo.logout();
    _user = null;
    _error = null;
    _status = AuthStatus.unauthenticated;
    _isBusy = false;
    notifyListeners();
  }

  void handleSessionExpired() {
    _user = null;
    _status = AuthStatus.unauthenticated;
    _error = 'Your session expired. Please sign in again.';
    notifyListeners();
  }

  void clearError() {
    if (_error != null) {
      _error = null;
      notifyListeners();
    }
  }
}
