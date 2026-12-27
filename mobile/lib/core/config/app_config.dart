class AppConfig {
  const AppConfig._();

  static const String appName = 'RoomLedger';

  /// Live cloud backend deployed on Render (Singapore).
  static const String defaultProdUrl = 'https://roomledger-api.onrender.com';

  /// Override at build/run time if testing against local Spring Boot:
  ///   flutter run --dart-define=API_BASE_URL=http://localhost:8081
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl =>
      _envBaseUrl.isNotEmpty ? _envBaseUrl : defaultProdUrl;
}
