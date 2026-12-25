abstract final class AppConfig {
  static const apiUrl = String.fromEnvironment('API_URL');
  static const appKey = String.fromEnvironment('APP_KEY');

  static bool get isComplete => apiUrl.isNotEmpty && appKey.isNotEmpty;
}
