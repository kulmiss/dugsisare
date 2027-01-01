import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/content/models.dart';
import '../../core/storage/prefs.dart';
import '../auth/auth_controller.dart';
import 'quiz_engine.dart';

/// Who uses the phone now. Phones are often shared, so scores are kept per student.
int _userId(Ref ref) => switch (ref.read(authControllerProvider)) {
  SignedIn(:final user) => user.id,
  _ => 0,
};

/// Best and last score per quiz and student, on this phone.
class QuizScores {
  QuizScores(this._ref);
  final Ref _ref;
  String _key(String kind, int id) => 'quiz_$kind:${_userId(_ref)}:$id';
  SharedPreferences get _prefs => _ref.read(sharedPreferencesProvider);

  int? best(int id) => _prefs.getInt(_key('best', id));
  int? last(int id) => _prefs.getInt(_key('last', id));

  /// Best score in Exam mode only.
  int? examBest(int id) => _prefs.getInt(_key('exam_best', id));

  /// Saves and returns (isNewBest, previousLast).
  Future<(bool, int?)> record(
    int id,
    int score, {
    QuizMode mode = QuizMode.practice,
  }) async {
    final prevBest = best(id);
    final prevLast = last(id);
    await _prefs.setInt(_key('last', id), score);
    final isBest = prevBest == null || score > prevBest;
    if (isBest) await _prefs.setInt(_key('best', id), score);
    if (mode == QuizMode.exam && score > (examBest(id) ?? -1)) {
      await _prefs.setInt(_key('exam_best', id), score);
    }
    _changed();
    return (isBest && prevBest != null, prevLast);
  }

  /// The free questions of this quiz are done, so the page offers Premium instead.
  bool trialUsed(int id) => _prefs.getBool(_key('trial', id)) ?? false;
  Future<void> setTrialUsed(int id) async {
    await _prefs.setBool(_key('trial', id), true);
    _changed();
  }

  /// The pages under the quiz show the new score.
  void _changed() {
    if (_ref.mounted) _ref.invalidateSelf();
  }
}

final quizScoresProvider = Provider<QuizScores>(QuizScores.new);

/// A practice that was started and not finished.
class SavedPractice {
  const SavedPractice({
    required this.quizId,
    required this.examId,
    required this.subjectId,
    required this.title,
    required this.answers,
    required this.spent,
    required this.at,
    required this.total,
  });
  final int quizId;
  final int? examId;
  final int subjectId;
  final String title;

  /// Chosen option by question id.
  final Map<int, int> answers;
  final Duration spent;

  /// The question to go on with, counted from 1.
  final int at;
  final int total;

  factory SavedPractice.fromJson(Map<String, dynamic> j) => SavedPractice(
    quizId: j['quiz_id'] as int,
    examId: j['exam_id'] as int?,
    subjectId: j['subject_id'] as int,
    title: j['title'] as String,
    answers: {
      for (final e in (j['answers'] as Map<String, dynamic>).entries)
        int.parse(e.key): e.value as int,
    },
    spent: Duration(seconds: j['seconds'] as int),
    at: j['at'] as int,
    total: j['total'] as int,
  );

  Map<String, dynamic> toJson() => {
    'quiz_id': quizId,
    'exam_id': examId,
    'subject_id': subjectId,
    'title': title,
    'answers': {for (final e in answers.entries) '${e.key}': e.value},
    'seconds': spent.inSeconds,
    'at': at,
    'total': total,
  };
}

/// Practices that were started and not finished, last used first. Kept on the phone, so
/// a student can close the app at question 17 and go on from there later.
class PracticeStore extends Notifier<List<SavedPractice>> {
  /// More than anyone goes on with. Keeps the list small.
  static const _most = 20;
  late String _key;

  @override
  List<SavedPractice> build() {
    final auth = ref.watch(authControllerProvider);
    _key = 'practice:${auth is SignedIn ? auth.user.id : 0}';
    final raw = ref.read(sharedPreferencesProvider).getString(_key);
    if (raw == null) return const [];
    try {
      return [
        for (final j in jsonDecode(raw) as List)
          SavedPractice.fromJson(j as Map<String, dynamic>),
      ];
    } catch (_) {
      return const [];
    }
  }

  SavedPractice? of(int quizId) =>
      state.where((p) => p.quizId == quizId).firstOrNull;

  Future<void> save(SavedPractice p) =>
      _set([p, ...state.where((o) => o.quizId != p.quizId).take(_most - 1)]);

  Future<void> remove(int quizId) => of(quizId) == null
      ? Future.value()
      : _set(state.where((p) => p.quizId != quizId).toList());

  Future<void> _set(List<SavedPractice> next) async {
    state = next;
    await ref
        .read(sharedPreferencesProvider)
        .setString(_key, jsonEncode([for (final p in next) p.toJson()]));
  }
}

final practiceStoreProvider =
    NotifierProvider<PracticeStore, List<SavedPractice>>(PracticeStore.new);

/// What to show about one exam quiz in a list or on its page.
extension QuizScoreText on QuizScores {
  int? bestPercent(QuizSummary q) {
    final b = best(q.id);
    return b == null || q.questionCount == 0
        ? null
        : (b * 100 / q.questionCount).round().clamp(0, 100);
  }
}
