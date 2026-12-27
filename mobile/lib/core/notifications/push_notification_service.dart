import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../network/api_client.dart';

const String kRoomLedgerChannelId = 'roomledger_alerts';
const String kRoomLedgerChannelName = 'RoomLedger Alerts';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Ignore if already initialized or unavailable in this isolate.
  }
}

/// Manages Firebase Cloud Messaging (Android) and foreground local notifications.
/// Safe no-op on Web and during widget tests.
class PushNotificationService {
  PushNotificationService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _isAuthenticated = false;
  String? _lastRegisteredToken;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;

  Future<void> initialize() async {
    if (_initialized || kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      await _localNotifications.initialize(
        settings: const InitializationSettings(android: androidInit),
      );

      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          kRoomLedgerChannelId,
          kRoomLedgerChannelName,
          description: 'Expenses, payments, approvals, duties, notices, and poll updates.',
          importance: Importance.high,
          playSound: true,
        ),
      );

      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      _foregroundSub = FirebaseMessaging.onMessage.listen(_showForegroundNotification);
      // Using classic FCM registration tokens to match backend MulticastMessage.addAllTokens().
      // ignore: deprecated_member_use
      _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
        if (_isAuthenticated) {
          _sendTokenToBackend(newToken);
        }
      });

      _initialized = true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('PushNotificationService init skipped: $e');
      }
    }
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final title = message.notification?.title ?? message.data['title']?.toString();
    final body = message.notification?.body ?? message.data['body']?.toString();
    if ((title == null || title.isEmpty) && (body == null || body.isEmpty)) {
      return;
    }
    try {
      await _localNotifications.show(
        id: message.hashCode & 0x7fffffff,
        title: title ?? 'RoomLedger',
        body: body ?? '',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            kRoomLedgerChannelId,
            kRoomLedgerChannelName,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Foreground notification error: $e');
      }
    }
  }

  Future<void> syncToken() async {
    _isAuthenticated = true;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) {
      return;
    }
    try {
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _sendTokenToBackend(token);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('FCM getToken failed: $e');
      }
    }
  }

  Future<void> _sendTokenToBackend(String token) async {
    try {
      await _api.dio.post<dynamic>(
        '/api/v1/devices/register',
        data: {
          'fcmToken': token,
          'platform': 'ANDROID',
        },
      );
      _lastRegisteredToken = token;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Device token registration failed: $e');
      }
    }
  }

  Future<void> unregisterCurrentToken() async {
    _isAuthenticated = false;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android || !_initialized) {
      return;
    }
    try {
      // ignore: deprecated_member_use
      final token = _lastRegisteredToken ?? await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _api.dio.delete<dynamic>(
          '/api/v1/devices',
          data: {'fcmToken': token},
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Device token unregister failed: $e');
      }
    } finally {
      _lastRegisteredToken = null;
    }
  }

  void dispose() {
    _tokenRefreshSub?.cancel();
    _foregroundSub?.cancel();
  }
}
