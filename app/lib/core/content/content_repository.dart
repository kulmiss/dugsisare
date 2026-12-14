import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/quiz/quiz_models.dart';
import '../api/api_client.dart';
import '../storage/prefs.dart';
import 'models.dart';

/// Loads lists from the server and keeps the last copy, so the app works offline.
class ContentRepository {
  ContentRepository(this._dio, this._prefs);
  final Dio _dio;
  final SharedPreferences _prefs;

  Future<Map<String, dynamic>> _getCached(String path) async {
    final key = 'cache:$path';
    try {
      final res = await _dio.get<Map<String, dynamic>>(path);
      final data = res.data!;
      await _prefs.setString(key, jsonEncode(data));
      return data;
    } on DioException catch (e) {
      final saved = _prefs.getString(key);
      // A 4xx about this user (sign-in, premium) must reach the UI; network and server errors use the copy.
      final status = e.response?.statusCode;
      final userError = status != null && status >= 400 && status < 500;
      if (saved != null && !userError) {
        return jsonDecode(saved) as Map<String, dynamic>;
      }
      throw toApiException(e);
    }
  }

  Map<String, dynamic>? _saved(String path) {
    final s = _prefs.getString('cache:$path');
    return s == null ? null : jsonDecode(s) as Map<String, dynamic>;
  }

  Future<Catalog> catalog() async =>
      Catalog.fromJson(await _getCached('/catalog'));
  Catalog? savedCatalog() => switch (_saved('/catalog')) {
    final m? => Catalog.fromJson(m),
    _ => null,
  };

  Future<SubjectDetail> subject(int id) async =>
      SubjectDetail.fromJson(await _getCached('/subjects/$id'));

  Future<AppConfig> config() async {
    try {
      return AppConfig.fromJson(await _getCached('/config'));
    } catch (_) {
      return AppConfig.fallback;
    }
  }

  /// Quizzes are kept after the first open, so they work offline too.
  Future<QuizData> quiz(int id) async =>
      QuizData.fromJson(await _getCached('/quizzes/$id'));
}

final contentRepositoryProvider = Provider<ContentRepository>(
  (ref) => ContentRepository(
    ref.watch(dioProvider),
    ref.watch(sharedPreferencesProvider),
  ),
);

final catalogProvider = FutureProvider<Catalog>(
  (ref) => ref.watch(contentRepositoryProvider).catalog(),
);

final subjectProvider = FutureProvider.family<SubjectDetail, int>(
  (ref, id) => ref.watch(contentRepositoryProvider).subject(id),
);

final configProvider = FutureProvider<AppConfig>(
  (ref) => ref.watch(contentRepositoryProvider).config(),
);
