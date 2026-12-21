import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import '../device/device_id.dart';
import '../env/env.dart';
import '../../router.dart' show rootNavigatorKey;

/// True only when the server definitively rejected the refresh token
/// (expired / invalid / revoked / blacklisted). Network errors, timeouts
/// and 5xx are transient: tokens must survive them, otherwise a flaky
/// connection during e.g. starting a live appears as a forced logout.
bool isDefinitiveAuthFailure(int? statusCode, dynamic body) {
  if (statusCode != 400 && statusCode != 401) return false;
  final text = '$body'.toLowerCase();
  return text.contains('token_not_valid') ||
      text.contains('token is expired') ||
      text.contains('token is invalid') ||
      text.contains('invalid grant') ||
      text.contains('revoked') ||
      text.contains('blacklist') ||
      // Custom refresh view (accounts/views.py): a rotated-out or revoked
      // device session answers with this wording, not SimpleJWT codes.
      // Without it the client kept dead tokens and every request 401'd.
      text.contains('session is no longer active') ||
      text.contains('sign in again');
}

class ApiClient {
  static Future<String?>? _refreshInFlight;

  /// Fired when the session is definitively dead (refresh rejected by the
  /// server or no refresh token stored). Wired by AuthNotifier; the
  /// interceptor itself never touches Riverpod state.
  static void Function()? onSessionExpired;

  static final ApiClient _instance = ApiClient._internal();

  /// One shared client for the whole app: a single Dio + interceptor keeps
  /// the single-flight refresh honest (each `ApiClient()` used to build its
  /// own Dio, so concurrent 401s raced between interceptors).
  factory ApiClient() => _instance;

  late final Dio dio;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  ApiClient._internal() {
    dio = Dio(
      BaseOptions(
        baseUrl: Env.apiBaseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 45),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    dio.interceptors.add(_authInterceptor());
    // A connection failure (nothing answered) retries once per deployment.
    // An HTTP answer -- even a 500 -- is final: retrying a rejected login on
    // the other host would only hide the error.
    dio.interceptors.add(_baseUrlFailover());
  }

  Interceptor _baseUrlFailover() {
    return InterceptorsWrapper(
      onError: (error, handler) async {
        const connectionFailures = {
          DioExceptionType.connectionError,
          DioExceptionType.connectionTimeout,
          DioExceptionType.receiveTimeout,
          DioExceptionType.sendTimeout,
        };
        if (!connectionFailures.contains(error.type)) {
          return handler.next(error);
        }
        final options = error.requestOptions;
        final tried = <String>{
          ...?(options.extra['triedBaseUrls'] as List?)?.cast<String>(),
          options.baseUrl,
        };
        String? next;
        for (final url in Env.apiBaseUrls) {
          if (!tried.contains(url)) {
            next = url;
            break;
          }
        }
        if (next == null) return handler.next(error);
        try {
          final response = await dio.request<dynamic>(
            options.path.startsWith('http') ? options.path : '$next${options.path}',
            data: options.data,
            queryParameters: options.queryParameters,
            options: Options(
              method: options.method,
              headers: options.headers,
              contentType: options.contentType,
              responseType: options.responseType,
              extra: {...options.extra, 'triedBaseUrls': tried.toList()},
            ),
            cancelToken: options.cancelToken,
          );
          return handler.resolve(response);
        } catch (_) {
          return handler.next(error);
        }
      },
    );
  }

  Future<void> _expireSession() async {
    await _storage.deleteAll();
    onSessionExpired?.call();
  }

  Interceptor _authInterceptor() {
    return InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _storage.read(key: 'access_token');
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        // Media posts upload large payloads: the web gives /feed/create/ 120s.
        if (options.path.startsWith('/feed/create/')) {
          options.connectTimeout = const Duration(seconds: 30);
          options.sendTimeout = const Duration(seconds: 120);
          options.receiveTimeout = const Duration(seconds: 120);
        }
        // Device sessions: the backend stores this to attribute logins.
        options.headers['X-Device-Id'] = await DeviceId.get();
        handler.next(options);
      },
      onResponse: (response, handler) {
        // The backend wraps payloads in a {success, data, message} envelope.
        // Typed repositories parse the body directly, so unwrap the envelope
        // for the auth + onboarding namespaces — other screens read the
        // envelope themselves (res.data['data']) and must stay untouched.
        final path = response.requestOptions.path;
        final data = response.data;
        if (data is Map &&
            data.containsKey('data') &&
            (path.startsWith('/auth/') ||
                path.startsWith('/profiles/onboarding/') ||
                path == '/profiles/me/')) {
          response.data = data['data'];
        }
        handler.next(response);
      },
      onError: (error, handler) async {
        // Stale-consent / incomplete-onboarding gate: the backend blocks
        // app-data calls with 403 consent_required. Send the user to
        // onboarding where acceptance happens (mirrors the web client).
        // Covers cold starts where the router gate can't see the profile yet.
        final bodyData = error.response?.data is Map
            ? (error.response!.data as Map)['data']
            : null;
        if (error.response?.statusCode == 403 &&
            bodyData is Map &&
            bodyData['consent_required'] == true) {
          final navContext = rootNavigatorKey.currentContext;
          if (navContext != null) {
            GoRouter.of(navContext).go('/onboarding');
          }
          handler.next(error);
          return;
        }
        final alreadyRetried =
            error.requestOptions.extra['authRetried'] == true;
        if (error.response?.statusCode == 401 && !alreadyRetried) {
          final refreshToken = await _storage.read(key: 'refresh_token');
          if (refreshToken == null) {
            // Nothing to renew with: the session is definitively over.
            await _expireSession();
            handler.next(error);
            return;
          }
          try {
            final newAccess = await (_refreshInFlight ??= _refresh(
              refreshToken,
            ));
            _refreshInFlight = null;
            if (newAccess == null) {
              // Malformed success body — treat as transient, keep tokens.
              handler.next(error);
              return;
            }
            error.requestOptions.headers['Authorization'] = 'Bearer $newAccess';
            error.requestOptions.extra['authRetried'] = true;
            final retry = await dio.fetch(error.requestOptions);
            handler.resolve(retry);
            return;
          } on DioException catch (refreshError) {
            _refreshInFlight = null;
            if (isDefinitiveAuthFailure(
              refreshError.response?.statusCode,
              refreshError.response?.data,
            )) {
              await _expireSession();
            }
            // Transient (network/5xx/timeout): keep the stored tokens so
            // the next request can succeed once connectivity returns.
            handler.next(error);
            return;
          } catch (_) {
            _refreshInFlight = null;
            handler.next(error);
            return;
          }
        }
        handler.next(error);
      },
    );
  }

  Future<String?> _refresh(String refreshToken) async {
    final response = await Dio(
      BaseOptions(baseUrl: Env.apiBaseUrl),
    ).post('/auth/token/refresh/', data: {'refresh': refreshToken});
    final raw = response.data;
    final body = (raw is Map && raw['data'] is Map)
        ? raw['data'] as Map<String, dynamic>
        : raw as Map<String, dynamic>;
    final newAccess = body['access'] as String?;
    if (newAccess == null) return null;
    await _storage.write(key: 'access_token', value: newAccess);
    await _storage.write(
      key: 'refresh_token',
      value: body['refresh'] as String? ?? refreshToken,
    );
    return newAccess;
  }
}
