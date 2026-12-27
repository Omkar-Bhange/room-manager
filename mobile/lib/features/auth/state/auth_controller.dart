import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/notifications/push_notification_service.dart';
import '../../../core/storage/token_storage.dart';
import '../data/auth_models.dart';
import '../data/auth_repository.dart';

enum AuthStatus { checking, unauthenticated, authenticated }

class AuthController extends ChangeNotifier {
  AuthController({
    required AuthRepository authRepository,
    required TokenStorage tokenStorage,
    PushNotificationService? pushService,
  })  : _authRepo = authRepository,
        _storage = tokenStorage,
        _push = pushService;

  final AuthRepository _authRepo;
  final TokenStorage _storage;
  final PushNotificationService? _push;

  AuthStatus _status = AuthStatus.checking;
  UserProfile? _user;
  bool _isBusy = false;
  String? _error;
  String? _statusMessage;

  AuthStatus get status => _status;
  UserProfile? get user => _user;
  bool get isBusy => _isBusy;
  String? get error => _error;
  String? get statusMessage => _statusMessage;

  Future<void> bootstrap() async {
    _status = AuthStatus.checking;
    _error = null;
    _statusMessage = null;
    notifyListeners();

    // Fire-and-forget warm-up ping while app boots.
    _authRepo.warmUpServer();

    final access = await _storage.getAccessToken();
    final refresh = await _storage.getRefreshToken();
    if ((access == null || access.isEmpty) && (refresh == null || refresh.isEmpty)) {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    // If we have a cached profile, let the user straight into the app immediately
    // and silently verify/refresh in the background. Never log out on network/timeout!
    final cachedUser = await _authRepo.getCachedUser();
    if (cachedUser != null) {
      _user = cachedUser;
      _status = AuthStatus.authenticated;
      notifyListeners();
      _push?.syncToken();
      _verifySessionInBackground();
      return;
    }

    // First launch after upgrading from an older build (tokens exist, no cached profile yet).
    try {
      _user = await _authRepo.me(
        onStatus: (msg) {
          _statusMessage = msg;
          notifyListeners();
        },
      );
      _status = AuthStatus.authenticated;
      _push?.syncToken();
    } on ApiException catch (e) {
      if (e.isAuthFailure) {
        await _storage.clearTokens();
        _user = null;
        _status = AuthStatus.unauthenticated;
        _error = 'Your session expired. Please sign in again.';
      } else {
        // Transient error (server waking up / offline): KEEP tokens so user stays logged in!
        _status = AuthStatus.unauthenticated;
        _error = e.message;
      }
    } finally {
      _statusMessage = null;
      notifyListeners();
    }
  }

  Future<void> _verifySessionInBackground() async {
    try {
      final fresh = await _authRepo.me();
      _user = fresh;
      notifyListeners();
    } on ApiException catch (e) {
      if (e.isAuthFailure) {
        await _storage.clearTokens();
        _user = null;
        _status = AuthStatus.unauthenticated;
        _error = 'Your session expired. Please sign in again.';
        notifyListeners();
      }
      // On timeout / offline / 5xx: keep the user signed in!
    }
  }

  Future<bool> login({required String email, required String password}) async {
    _isBusy = true;
    _error = null;
    _statusMessage = 'Signing in…';
    notifyListeners();
    try {
      final res = await _authRepo.login(
        email: email,
        password: password,
        onStatus: (msg) {
          _statusMessage = msg;
          notifyListeners();
        },
      );
      _user = res.user;
      _status = AuthStatus.authenticated;
      _push?.syncToken();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _isBusy = false;
      _statusMessage = null;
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
    _statusMessage = 'Creating your account…';
    notifyListeners();
    try {
      final res = await _authRepo.register(
        name: name,
        email: email,
        phone: phone,
        password: password,
        onStatus: (msg) {
          _statusMessage = msg;
          notifyListeners();
        },
      );
      _user = res.user;
      _status = AuthStatus.authenticated;
      _push?.syncToken();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _isBusy = false;
      _statusMessage = null;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _isBusy = true;
    _statusMessage = null;
    notifyListeners();
    await _push?.unregisterCurrentToken();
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
    _statusMessage = null;
    notifyListeners();
  }

  void clearError() {
    if (_error != null) {
      _error = null;
      notifyListeners();
    }
  }
}
