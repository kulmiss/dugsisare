import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_controller.dart';
import '../config/env.dart';
import '../storage/secure_store.dart';

/// Thrown for any API problem, with a short code the UI can map to text.
class ApiException implements Exception {
  ApiException(this.code, [this.status, this.refused = false]);
  final String code;
  final int? status;

  /// True when our own server said no to this request. See [isRefusal].
  final bool refused;
  bool get isOffline => code == 'offline';
  @override
  String toString() => 'ApiException($code, $status)';
}

/// How providers retry a failed load (used by every ProviderScope of the app).
/// Riverpod's own default retries 10 times over about 40 seconds while the screen
/// shows a spinner. A refusal from the server (4xx: sign-in, Premium, not found)
/// never changes on a retry, so it shows at once; network or server trouble is
/// tried twice more, quickly, then the screen shows "Try again".
Duration? apiRetry(int retryCount, Object error) {
  if (error is! Exception) return null; // a bug, not bad luck
  final status = error is ApiException ? error.status : null;
  if (status != null && status >= 400 && status < 500) return null;
  if (retryCount >= 2) return null;
  return Duration(milliseconds: 300 * (retryCount + 1));
}

/// Fires when the server answers "feature_off". The config listens and fetches the switches.
/// Kept apart from the config so the network layer does not depend on it.
final featureOffEventsProvider = Provider<StreamController<void>>((ref) {
  final c = StreamController<void>.broadcast();
  ref.onDispose(c.close);
  return c;
});

/// Tests swap the network layer here and keep the real interceptors.
final httpAdapterProvider = Provider<HttpClientAdapter?>((ref) => null);

final dioProvider = Provider<Dio>((ref) {
  final store = ref.watch(secureStoreProvider);
  final featureOff = ref.watch(featureOffEventsProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Accept': 'application/json'},
    ),
  );
  final adapter = ref.watch(httpAdapterProvider);
  if (adapter != null) dio.httpClientAdapter = adapter;
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (o, h) async {
        String? token;
        try {
          token = await store.readToken();
        } catch (_) {
          // The phone's keystore cannot be read. Without this the request would never
          // finish; now it goes out signed out, so the lists still load.
        }
        if (token != null) o.headers['Authorization'] = 'Bearer $token';
        h.next(o);
      },
      onError: (e, h) async {
        // Token removed by the admin, or the account was banned: sign out on this phone.
        final status = e.response?.statusCode;
        final data = e.response?.data;
        final banned = status == 403 && data is Map && data['code'] == 'banned';
        if (status == 401 || banned) {
          final sent = e.requestOptions.headers['Authorization'];
          // A slow answer to an older sign-in must not end the one made since. Without a
          // token at all (Android emptied the keystore) only signing in again helps.
          bool same;
          try {
            final current = await store.readToken();
            same = sent == (current == null ? null : 'Bearer $current');
          } catch (_) {
            same = false; // the keystore cannot be read just now
          }
          if (same &&
              ref.mounted &&
              ref.read(authControllerProvider) is SignedIn) {
            ref.read(authControllerProvider.notifier).forceSignedOut();
          }
        }
        // The admin switched something off since the last check: fetch the switches now.
        if (status == 403 && data is Map && data['code'] == 'feature_off') {
          featureOff.add(null);
        }
        h.next(e);
      },
    ),
  );
  return dio;
});

/// Our own server says no with a 4xx and always answers in JSON. A web page comes from
/// the web host or a Wi-Fi sign-in page and says nothing about what was asked.
/// "Too many requests" is not a no either: later it works.
bool isRefusal(int status, Object? body) =>
    status >= 400 && status < 500 && status != 429 && body is Map;

ApiException toApiException(Object e) {
  if (e is ApiException) return e;
  if (e is DioException) {
    final status = e.response?.statusCode;
    if (status == null) return ApiException('offline');
    final data = e.response?.data;
    final code = data is Map && data['code'] is String
        ? data['code'] as String
        : 'http_$status';
    return ApiException(code, status, isRefusal(status, data));
  }
  return ApiException('unknown');
}
