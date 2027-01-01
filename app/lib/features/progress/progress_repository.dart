import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/api/api_client.dart';
import '../../core/content/content_repository.dart';
import '../../core/storage/prefs.dart';
import '../../core/widgets/format.dart';
import '../auth/auth_controller.dart';
import '../notifications/notification_history.dart';
import '../premium/premium_access.dart';
import '../quiz/mistakes.dart';
import '../quiz/quiz_engine.dart';
import 'progress_models.dart';

/// Progress lives on the server. The last copy is kept per student for offline use,
/// and finished quizzes wait in a queue until the phone is online.
class ProgressRepository {
  ProgressRepository(
    this._dio,
    this._prefs,
    this._userId,
    this._now, {
    this.gradeId,
    this.signedInId,
  });
  final Dio _dio;
  final SharedPreferences _prefs;
  final int? _userId;
  final DateTime Function() _now;

  /// Who is signed in right now. Requests carry the sign-in of that moment, so work that
  /// started for one student must stop once another one uses the phone.
  final int? Function()? signedInId;
  bool get _stillHere => signedInId == null || signedInId!() == _userId;

  /// Scores and the plan are of this grade only. Null until the grades are loaded.
  final int? gradeId;

  Map<String, dynamic> get _query => {'grade_id': ?gradeId};
  String get _cacheKey =>
      ['progress', '$_userId', if (gradeId != null) '$gradeId'].join(':');
  String get _queueKey => 'pending_attempts:$_userId';

  ProgressSummary? saved() {
    final raw = _prefs.getString(_cacheKey);
    if (raw == null) return null;
    try {
      return ProgressSummary.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
        gradeId: gradeId,
      );
    } catch (_) {
      return null;
    }
  }

  /// Sends any waiting quizzes first, then loads the latest progress.
  /// Offline: the saved copy, if there is one.
  Future<ProgressSummary> load() async {
    if (_userId == null) throw ApiException('signed_out', 401);
    await flush();
    await _flushReports();
    if (!_stillHere) throw ApiException('signed_out', 401);
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/progress',
        queryParameters: _query,
      );
      await _prefs.setString(_cacheKey, jsonEncode(res.data));
      return ProgressSummary.fromJson(res.data!, gradeId: gradeId);
    } on DioException catch (e) {
      final copy = saved();
      if (copy != null && e.response?.statusCode != 401) return copy;
      throw toApiException(e);
    }
  }

  // -------------------------------------------------------------- badges

  /// Starts with "progress:", so signing out removes it with the scores.
  String get _badgesKey => 'progress:badges:$_userId';

  /// All badges. Offline: the saved copy, if there is one.
  Future<BadgeList> badges() async {
    if (_userId == null) throw ApiException('signed_out', 401);
    await flush(); // a quiz that waits can earn one
    if (!_stillHere) throw ApiException('signed_out', 401);
    try {
      final res = await _dio.get<Map<String, dynamic>>('/badges');
      await _prefs.setString(_badgesKey, jsonEncode(res.data));
      return BadgeList.fromJson(res.data!);
    } on DioException catch (e) {
      final saved = _decode(_prefs.getString(_badgesKey) ?? '');
      if (saved != null && e.response?.statusCode != 401) {
        return BadgeList.fromJson(saved);
      }
      throw toApiException(e);
    }
  }

  /// Remembers how many badges the student has seen on the badges page.
  /// True when there are more than last time.
  bool seeBadges(int earned) {
    final key = 'badges_seen:$_userId';
    final before = _prefs.getInt(key) ?? 0;
    if (earned <= before) return false;
    unawaited(_prefs.setInt(key, earned));
    return true;
  }

  // ------------------------------------------------------------ attempts

  List<Map<String, dynamic>> pending() {
    final raw = _prefs.getStringList(_queueKey) ?? const [];
    return [for (final s in raw) ?_decode(s)];
  }

  Map<String, dynamic>? _decode(String s) {
    try {
      return jsonDecode(s) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Keeps a finished quiz on the phone and tries to send it. Questions of several exams
  /// (by topic, or My mistakes) have a subject and no quiz.
  /// Returns the keys of the badges it earned; none while it waits for internet.
  Future<List<String>> recordAttempt({
    int? quizId,
    int? subjectId,
    required QuizMode mode,
    required QuizResult result,
  }) async {
    final user = _userId;
    if (user == null || result.items.isEmpty) return const [];
    final mixed = mode == QuizMode.topic || mode == QuizMode.mistakes;
    if (subjectId != null) {
      await MistakesController.update(_prefs, user, subjectId, result.items);
    }
    final id = const Uuid().v4();
    final attempt = {
      'client_id': id,
      if (mixed) 'subject_id': subjectId else 'quiz_id': quizId,
      'mode': mode.name,
      'duration_seconds': result.elapsed.inSeconds,
      'completed_at': _now().toUtc().toIso8601String(),
      'answers': [
        for (final i in result.items)
          {'question_id': i.question.id, 'chosen': i.chosen},
      ],
    };
    final list = _prefs.getStringList(_queueKey) ?? <String>[];
    // A very long offline spell should not fill the phone: keep the newest 100.
    final next = [...list, jsonEncode(attempt)];
    await _prefs.setStringList(
      _queueKey,
      next.length > 100 ? next.sublist(next.length - 100) : next,
    );
    await flush();
    return _newBadges.remove(id) ?? const [];
  }

  // ------------------------------------------------------------- reports

  String get _reportsKey => 'pending_reports:$_userId';

  /// "Report a mistake" under a question. Returns true when it was sent, false when it
  /// waits on the phone for internet.
  Future<bool> report(int questionId, String reason) async {
    if (_userId == null) return false;
    final list = _prefs.getStringList(_reportsKey) ?? const [];
    final entry = jsonEncode({'question_id': questionId, 'reason': reason});
    if (!list.contains(entry)) {
      await _prefs.setStringList(_reportsKey, [...list, entry]);
    }
    await _flushReports();
    return !(_prefs.getStringList(_reportsKey) ?? const []).contains(entry);
  }

  Future<void> _flushReports() async {
    for (final raw in [...?_prefs.getStringList(_reportsKey)]) {
      if (!_stillHere) return;
      final item = _decode(raw);
      if (item != null) {
        try {
          await _dio.post<void>(
            '/questions/${item['question_id']}/reports',
            data: {'reason': item['reason']},
          );
        } on DioException catch (e) {
          // A question that is gone needs no report. Anything else: later.
          final x = toApiException(e);
          if (!x.refused || x.status == 401 || x.code == 'banned') return;
        }
      }
      final now = [...?_prefs.getStringList(_reportsKey)]..remove(raw);
      await _prefs.setStringList(_reportsKey, now);
    }
  }

  /// Badges by the id of the quiz that earned them, until its result asks for them.
  /// Shared like [_sending]: another copy of the repository may send the quiz.
  static final _newBadges = <String, List<String>>{};

  /// Queues being sent right now. Shared by every copy of the repository: the provider
  /// can build a new one while the old one is still sending.
  static final _sending = <String, Future<void>>{};

  /// Sends waiting quizzes in order. Stops at the first network problem and tries again later.
  /// A second call while one runs waits for it.
  Future<void> flush() async {
    if (_userId == null) return;
    final running = _sending[_queueKey];
    if (running != null) return running;
    final done = Completer<void>();
    _sending[_queueKey] = done.future;
    try {
      while (true) {
        final list = _prefs.getStringList(_queueKey) ?? const [];
        if (list.isEmpty || !_stillHere) return;
        final raw = list.first;
        final item = _decode(raw);
        var drop = item == null;
        if (item != null) {
          try {
            final res = await _dio.post<Map<String, dynamic>>(
              '/attempts',
              data: item,
            );
            if (res.data?['new_badges'] case final List keys
                when keys.isNotEmpty) {
              _newBadges['${item['client_id']}'] = [
                ...keys.whereType<String>(),
              ];
            }
            drop = true;
          } on DioException catch (e) {
            // The server refused this one for good (quiz removed, bad data): drop it.
            // Offline, server trouble, sign-in, a blocked account, rate limit or quizzes
            // paused by the admin: keep it for later.
            final x = toApiException(e);
            if (x.refused &&
                x.status != 401 &&
                x.code != 'banned' &&
                x.code != 'feature_off') {
              drop = true;
            } else {
              return;
            }
          }
        }
        if (drop) {
          // Remove this item, not "the first one": the queue may have changed while it was
          // sent (a new quiz pushed the oldest out of the 100), and the first may be unsent.
          final now = [...?_prefs.getStringList(_queueKey)];
          if (now.remove(raw)) await _prefs.setStringList(_queueKey, now);
        }
      }
    } finally {
      unawaited(_sending.remove(_queueKey));
      done.complete();
    }
  }

  // ---------------------------------------------------------- study plan

  Future<StudyPlan> plan() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/study-plan',
        queryParameters: _query,
      );
      return StudyPlan.fromJson(res.data!);
    } on DioException catch (e) {
      throw toApiException(e);
    }
  }

  Future<StudyPlan> setGoal(int? goal) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>(
        '/study-plan',
        queryParameters: _query,
        data: {'daily_goal': goal},
      );
      return StudyPlan.fromJson(res.data!);
    } on DioException catch (e) {
      throw toApiException(e);
    }
  }
}

final progressRepositoryProvider = Provider<ProgressRepository>((ref) {
  final auth = ref.watch(authControllerProvider);
  // Not "ref": this repository can still be sending after a newer one took its place.
  final container = ref.container;
  return ProgressRepository(
    ref.watch(dioProvider),
    ref.watch(sharedPreferencesProvider),
    auth is SignedIn ? auth.user.id : null,
    ref.watch(clockProvider),
    gradeId: ref.watch(currentGradeIdProvider),
    signedInId: () => switch (container.read(authControllerProvider)) {
      SignedIn(:final user) => user.id,
      _ => null,
    },
  );
});

/// Latest progress. Shows the saved copy at once, then the fresh one.
final progressProvider = FutureProvider<ProgressSummary?>((ref) async {
  final repo = ref.watch(progressRepositoryProvider);
  if (ref.watch(authControllerProvider) is! SignedIn) return null;
  final f = ref.watch(featuresProvider);
  // Nothing on screen uses it while both are switched off.
  if (!f.progress && !f.streaks) return repo.saved();
  if (repo.gradeId == null) {
    // First open: wait for the grades, so the scores are asked for once and for the right one.
    try {
      final catalog = await ref.watch(catalogProvider.future);
      // The grade is known now, so this runs again with it.
      if (catalog.grades.isNotEmpty) return null;
    } catch (_) {
      // Offline: the server uses the grade of the account.
    }
    if (!ref.mounted) return null;
  }
  // Coming back to the app: send quizzes finished offline and load what changed.
  // At most every 5 minutes, unless a quiz is still waiting to be sent.
  final loadedAt = DateTime.now();
  final lifecycle = AppLifecycleListener(
    onResume: () {
      final recent =
          DateTime.now().difference(loadedAt) < const Duration(minutes: 5);
      if (recent && repo.pending().isEmpty) return;
      ref.invalidateSelf();
    },
  );
  ref.onDispose(lifecycle.dispose);
  final before = repo.saved()?.badges?.earned ?? 0;
  final summary = await repo.load();
  // A new badge is in the notifications too: show the dot on the bell.
  if (ref.mounted && (summary.badges?.earned ?? 0) > before) {
    ref.invalidate(notificationHistoryProvider);
  }
  return summary;
});

/// The scores of the grade on screen. After a change of grade the old answer stays in
/// [progressProvider] until the new one arrives, so it is skipped here.
final gradeProgressProvider = Provider<ProgressSummary?>((ref) {
  final repo = ref.watch(progressRepositoryProvider);
  final loaded = ref.watch(progressProvider).value;
  return loaded != null && loaded.gradeId == repo.gradeId
      ? loaded
      : repo.saved();
});

/// The streak to show on Home: fresh if loaded, else the saved copy.
final streakProvider = Provider<Streak?>((ref) {
  if (ref.watch(authControllerProvider) is! SignedIn) return null;
  return ref.watch(progressProvider).value?.streak ??
      ref.watch(progressRepositoryProvider).saved()?.streak;
});

/// The badges page. Loaded again each time it opens.
final badgesProvider = FutureProvider.autoDispose<BadgeList>(
  (ref) => ref.watch(progressRepositoryProvider).badges(),
);

/// True when the study plan is for this student: Premium, or the admin made it free.
final studyPlanOpenProvider = Provider<bool>(
  (ref) =>
      ref.watch(premiumActiveProvider) ||
      !ref.watch(accessProvider).studyPlanPremium,
);

/// The study plan. Changing the goal shows the server's new plan at once.
class StudyPlanController extends AsyncNotifier<StudyPlan> {
  @override
  Future<StudyPlan> build() async {
    final repo = ref.watch(progressRepositoryProvider);
    // Watched, so buying Premium loads the plan. Without this, the refusal from
    // before the payment stayed on screen as "Could not load".
    if (!ref.watch(studyPlanOpenProvider)) {
      throw ApiException('premium_required', 402);
    }
    // "Today" and "this week" go out of date while the app sits in the background.
    final lifecycle = AppLifecycleListener(onResume: refreshQuietly);
    ref.onDispose(lifecycle.dispose);
    return repo.plan();
  }

  /// Loads the plan again and keeps the one on screen if that fails (offline).
  Future<void> refreshQuietly() async {
    final repo = ref.read(progressRepositoryProvider);
    try {
      await repo.flush(); // waiting quizzes count for today's goal
      final plan = await repo.plan();
      if (_isCurrent(repo)) state = AsyncData(plan);
    } on ApiException {
      // Keep what is shown.
    }
  }

  /// null goes back to the suggested goal. Throws [ApiException] on failure.
  Future<void> setGoal(int? goal) async {
    final repo = ref.read(progressRepositoryProvider);
    final plan = await repo.setGoal(goal);
    if (_isCurrent(repo)) state = AsyncData(plan);
  }

  /// False when the student changed grade while the answer was on its way.
  bool _isCurrent(ProgressRepository repo) =>
      ref.mounted && identical(repo, ref.read(progressRepositoryProvider));
}

final studyPlanProvider = AsyncNotifierProvider<StudyPlanController, StudyPlan>(
  StudyPlanController.new,
);
