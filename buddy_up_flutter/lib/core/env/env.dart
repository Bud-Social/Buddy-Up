import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Environment selector: set `--dart-define=APP_ENV=local` for local dev,
/// otherwise production (cloud) URLs are used.
///
/// Resolution order:
///   1. `--dart-define` value (highest priority)
///   2. `.env` file value
///   3. Built-in production fallback (cloud URLs)
class Env {
  static const String _envOverride = String.fromEnvironment('APP_ENV');

  // The live API. The old backend.buddyupfit.com host was served by Railway
  // and returned 404 once that deployment ended, so Northflank is primary.
  static const String prodApiBaseUrl = 'https://north-backend.buddyupfit.com/api/v1';
  static const String prodWsBaseUrl = 'wss://north-backend.buddyupfit.com';
  // No second live deployment today. `API_BASE_URL_2` / `WS_BASE_URL_2` in the
  // env file still add one without a code change.
  static const String prodApiBaseUrl2 = '';
  static const String prodWsBaseUrl2 = '';
  // BuddyUp-operated SFU endpoint. Override with LIVEKIT_URL for staging.
  static const String prodLivekitUrl = 'wss://buddy-up-hf40obqn.livekit.cloud';

  static const String localApiBaseUrl = 'http://localhost:8002/api/v1';
  static const String localWsBaseUrl = 'ws://localhost:8002';
  static const String localLivekitUrl = 'ws://localhost:7880';

  static bool get isLocal => _envOverride.toLowerCase() == 'local';

  /// HTTP base URL, primary first.
  ///
  /// `API_BASE_URL` is the main deployment; `API_BASE_URL_2` is only tried when
  /// the first cannot be reached at all (see the Dio failover interceptor).
  /// Duplicates collapse so a deployment that sets both to the same host does
  /// not retry itself.
  static List<String> get apiBaseUrls => _candidates(
        'API_BASE_URL', 'API_BASE_URL_2', prodApiBaseUrl, localApiBaseUrl,
        prodApiBaseUrl2,
      );

  static List<String> get wsBaseUrls => _candidates(
        'WS_BASE_URL', 'WS_BASE_URL_2', prodWsBaseUrl, localWsBaseUrl,
        prodWsBaseUrl2,
      );

  static String get apiBaseUrl => apiBaseUrls.first;
  static String get wsBaseUrl => wsBaseUrls.first;

  static List<String> _candidates(
    String primaryKey,
    String secondaryKey,
    String prodFallback,
    String localFallback,
    String secondaryFallback,
  ) {
    final primary = _pick(primaryKey, prodFallback, localFallback);
    final secondary = _get(secondaryKey, secondaryFallback);
    final seen = <String>{};
    return [
      primary,
      if (secondary.isNotEmpty) secondary,
    ]
        .map((url) => url.replaceAll(RegExp(r'/+$'), ''))
        .where((url) => url.isNotEmpty && seen.add(url))
        .toList();
  }
  static String get agoraAppId => _get('AGORA_APP_ID', '');
  static String get livekitUrl => _pick('LIVEKIT_URL', prodLivekitUrl, localLivekitUrl);
  static String get googleMapsKey => _get('GOOGLE_MAPS_KEY', '');
  /// Web client id for Google Sign-In (audience of the issued ID token).
  /// Required on Android when no google-services.json ships with the build.
  static String get googleServerClientId => _get('GOOGLE_SERVER_CLIENT_ID', '');
  static String get cloudinaryCloudName => _get('CLOUDINARY_CLOUD_NAME', '');
  static String get firebaseConfig => _get('FIREBASE_CONFIG', '');

  /// If running with APP_ENV=local, default to the local URL; otherwise use
  /// the production fallback. An explicit value in the env file wins.
  static String _pick(String key, String prodFallback, String localFallback) {
    final value = dotenv.maybeGet(key);
    if (value != null && value.isNotEmpty) return value;
    return isLocal ? localFallback : prodFallback;
  }

  static String _get(String key, String fallback) {
    final value = dotenv.maybeGet(key);
    return (value == null || value.isEmpty) ? fallback : value;
  }
}
