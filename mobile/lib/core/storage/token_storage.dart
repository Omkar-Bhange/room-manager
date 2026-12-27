import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TokenStorage {
  TokenStorage({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const _accessTokenKey = 'rm_access_token';
  static const _refreshTokenKey = 'rm_refresh_token';
  static const _lastRoomIdKey = 'rm_last_room_id';
  static const _cachedUserKey = 'rm_cached_user_json';

  final FlutterSecureStorage _secureStorage;

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.setString(_accessTokenKey, accessToken),
        prefs.setString(_refreshTokenKey, refreshToken),
      ]);
      return;
    }
    await Future.wait([
      _secureStorage.write(key: _accessTokenKey, value: accessToken),
      _secureStorage.write(key: _refreshTokenKey, value: refreshToken),
    ]);
  }

  Future<String?> getAccessToken() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_accessTokenKey);
    }
    return _secureStorage.read(key: _accessTokenKey);
  }

  Future<String?> getRefreshToken() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_refreshTokenKey);
    }
    return _secureStorage.read(key: _refreshTokenKey);
  }

  Future<void> clearTokens() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.remove(_accessTokenKey),
        prefs.remove(_refreshTokenKey),
        prefs.remove(_cachedUserKey),
      ]);
      return;
    }
    await Future.wait([
      _secureStorage.delete(key: _accessTokenKey),
      _secureStorage.delete(key: _refreshTokenKey),
      saveCachedUserJson(null),
    ]);
  }

  Future<void> saveCachedUserJson(String? json) async {
    final prefs = await SharedPreferences.getInstance();
    if (json == null) {
      await prefs.remove(_cachedUserKey);
    } else {
      await prefs.setString(_cachedUserKey, json);
    }
  }

  Future<String?> getCachedUserJson() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_cachedUserKey);
  }

  Future<void> saveLastRoomId(String? roomId) async {
    final prefs = await SharedPreferences.getInstance();
    if (roomId == null) {
      await prefs.remove(_lastRoomIdKey);
    } else {
      await prefs.setString(_lastRoomIdKey, roomId);
    }
  }

  Future<String?> getLastRoomId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastRoomIdKey);
  }
}
