import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/api_client.dart';
import '../../core/storage/prefs.dart';
import '../auth/auth_controller.dart';
import '../progress/progress_repository.dart';
import 'quiz_engine.dart';

/// The questions a student got wrong and has not got right since, newest first.
///
/// The phone keeps its own list, so it is right at once after a quiz and also without
/// internet. The server works it out from every saved quiz; its list replaces this one
/// when nothing on the phone is still waiting to be sent.
class MistakesController extends Notifier<List<int>> {
  MistakesController(this.subjectId);
  final int subjectId;

  static String _key(int? user, int subject) => 'mistakes:$user:$subject';

  @override
  List<int> build() {
    final auth = ref.watch(authControllerProvider);
    if (auth is! SignedIn) return const [];
    return _read(
      ref.read(sharedPreferencesProvider),
      _key(auth.user.id, subjectId),
    );
  }

  static List<int> _read(SharedPreferences p, String key) => [
    for (final s in p.getStringList(key) ?? const <String>[]) ?int.tryParse(s),
  ];

  /// Changes the list kept on the phone for a finished quiz.
  static Future<void> update(
    SharedPreferences prefs,
    int userId,
    int subjectId,
    List<ResultItem> items,
  ) async {
    final key = _key(userId, subjectId);
    final now = _read(prefs, key);
    for (final i in items) {
      now.remove(i.question.id);
      if (!i.isCorrect) now.insert(0, i.question.id);
    }
    await prefs.setStringList(key, [for (final id in now) '$id']);
  }

  /// Reads the phone's list again, after [update].
  void reload() => ref.invalidateSelf();

  /// Asks the server. Without internet the phone's own list stays.
  Future<void> refresh() async {
    final auth = ref.read(authControllerProvider);
    if (auth is! SignedIn) return;
    final repo = ref.read(progressRepositoryProvider);
    final prefs = ref.read(sharedPreferencesProvider);
    try {
      await repo.flush();
      if (!ref.mounted || repo.pending().isNotEmpty) return;
      final res = await ref
          .read(dioProvider)
          .get<Map<String, dynamic>>('/subjects/$subjectId/mistakes');
      final ids = (res.data!['question_ids'] as List).cast<int>();
      // A quiz finished meanwhile is newer than this answer.
      if (!ref.mounted || repo.pending().isNotEmpty) return;
      await prefs.setStringList(_key(auth.user.id, subjectId), [
        for (final id in ids) '$id',
      ]);
      if (ref.mounted) state = ids;
    } on DioException {
      // Offline, switched off or not Premium: the page shows what it can.
    }
  }
}

final mistakesProvider =
    NotifierProvider.family<MistakesController, List<int>, int>(
      MistakesController.new,
    );
