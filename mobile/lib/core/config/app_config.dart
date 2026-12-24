import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig._();

  static const String appName = 'RoomLedger';

  /// Override at build/run time with:
  ///   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8081
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }
    if (kIsWeb) {
      return 'http://localhost:8081';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Android Emulator maps host localhost to 10.0.2.2
      return 'http://10.0.2.2:8081';
    }
    return 'http://localhost:8081';
  }
}
