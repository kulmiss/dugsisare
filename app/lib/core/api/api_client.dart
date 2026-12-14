import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import '../storage/secure_store.dart';

/// Thrown for any API problem, with a short code the UI can map to text.
class ApiException implements Exception {
  ApiException(this.code, [this.status]);
  final String code;
  final int? status;
  bool get isOffline => code == 'offline';
  @override
  String toString() => 'ApiException($code, $status)';
}

final dioProvider = Provider<Dio>((ref) {
  final store = ref.watch(secureStoreProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Accept': 'application/json'},
    ),
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (o, h) async {
        final token = await store.readToken();
        if (token != null) o.headers['Authorization'] = 'Bearer $token';
        h.next(o);
      },
    ),
  );
  return dio;
});

ApiException toApiException(Object e) {
  if (e is ApiException) return e;
  if (e is DioException) {
    final status = e.response?.statusCode;
    if (status == null) return ApiException('offline');
    final data = e.response?.data;
    final code = data is Map && data['code'] is String
        ? data['code'] as String
        : 'http_$status';
    return ApiException(code, status);
  }
  return ApiException('unknown');
}
