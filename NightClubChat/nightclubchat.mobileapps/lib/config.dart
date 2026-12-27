abstract final class AppConfig {
  static const apiUrl = String.fromEnvironment('API_URL');
  static const appKey = String.fromEnvironment('APP_KEY');

  static const _required = {
    'API_URL': apiUrl,
    'APP_KEY': appKey,
    'FIREBASE_ANDROID_API_KEY': String.fromEnvironment(
      'FIREBASE_ANDROID_API_KEY',
    ),
    'FIREBASE_IOS_API_KEY': String.fromEnvironment('FIREBASE_IOS_API_KEY'),
  };

  static List<String> get missing => [
    for (final MapEntry(:key, :value) in _required.entries)
      if (value.isEmpty) key,
  ];
}
