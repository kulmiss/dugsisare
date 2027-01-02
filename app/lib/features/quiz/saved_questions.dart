import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/content/content_repository.dart';
import '../../core/storage/prefs.dart';
import '../auth/auth_controller.dart';
import '../premium/premium_access.dart';
import 'quiz_content.dart';
import 'quiz_models.dart';

/// Which question was saved, and where to find it. The question itself comes from its
/// quiz, so a corrected one shows corrected.
typedef SavedQuestion = ({int id, int quizId, int subjectId});

/// True when this student can save questions: signed in, switched on, and free or paid.
final savedOpenProvider = Provider<bool>(
  (ref) =>
      ref.watch(authControllerProvider) is SignedIn &&
      ref.watch(featuresProvider.select((f) => f.savedQuestions)) &&
      (ref.watch(premiumActiveProvider) ||
          !ref.watch(accessProvider).savedPremium),
);

/// The questions a student saved with the bookmark, newest first, of every subject.
///
/// The phone's list is right at once and without internet. What changed waits on the
/// phone until the server has it. The server's list then replaces this one, so the saved
/// questions are also there on a new phone.
class SavedQuestions extends Notifier<List<SavedQuestion>> {
  /// The most changes the server takes at once.
  static const _most = 200;

  /// Coming back to the app sooner than this does not ask again.
  static const _gap = Duration(minutes: 5);

  int? _user;
  DateTime? _askedAt;
  Future<void>? _running;

  String get _listKey => 'saved_questions:$_user';
  String get _pendingKey => 'pending_saved:$_user';

  @override
  List<SavedQuestion> build() {
    final auth = ref.watch(authControllerProvider);
    _user = auth is SignedIn ? auth.user.id : null;
    _running = null; // it belongs to the build before this one
    if (_user == null) return const [];
    if (ref.watch(savedOpenProvider)) {
      final lifecycle = AppLifecycleListener(
        onResume: () {
          final last = _askedAt;
          final recent = last != null && DateTime.now().difference(last) < _gap;
          if (!recent || _pending().isNotEmpty) unawaited(sync());
        },
      );
      ref.onDispose(lifecycle.dispose);
      Future.microtask(sync);
    }
    return _decode(
      ref.read(sharedPreferencesProvider).getString(_listKey),
      (j) => [for (final q in j as List) _question(q)],
      const [],
    );
  }

  static T _decode<T>(String? raw, T Function(Object?) read, T none) {
    if (raw == null) return none;
    try {
      return read(jsonDecode(raw));
    } catch (_) {
      return none;
    }
  }

  static SavedQuestion _question(Object? j) {
    final m = j! as Map<String, dynamic>;
    return (
      id: m['id'] as int,
      quizId: m['quiz_id'] as int,
      subjectId: m['subject_id'] as int,
    );
  }

  Future<void> _keep(List<SavedQuestion> list) {
    state = list;
    return ref
        .read(sharedPreferencesProvider)
        .setString(
          _listKey,
          jsonEncode([
            for (final q in list)
              {'id': q.id, 'quiz_id': q.quizId, 'subject_id': q.subjectId},
          ]),
        );
  }

  /// Saved (true) or taken out (false) by question id, oldest first. Not sent yet.
  Map<int, bool> _pending() => _decode(
    ref.read(sharedPreferencesProvider).getString(_pendingKey),
    (j) => {
      for (final e in (j! as Map<String, dynamic>).entries)
        int.parse(e.key): e.value as bool,
    },
    {},
  );

  Future<void> _keepPending(Map<int, bool> p) {
    final prefs = ref.read(sharedPreferencesProvider);
    return p.isEmpty
        ? prefs.remove(_pendingKey)
        : prefs.setString(
            _pendingKey,
            jsonEncode({for (final e in p.entries) '${e.key}': e.value}),
          );
  }

  bool has(int id) => state.any((q) => q.id == id);

  Future<void> set(SavedQuestion q, {required bool saved}) async {
    if (_user == null || has(q.id) == saved) return;
    final pending = _pending()
      ..remove(q.id) // so the newest change is the last one
      ..[q.id] = saved;
    final others = state.where((o) => o.id != q.id);
    // Both are in memory at once; only the writing takes time.
    final kept = _keepPending(pending);
    await Future.wait([
      kept,
      _keep([if (saved) q, ...others]),
    ]);
    if (ref.mounted) await sync();
  }

  /// Sends what changed and takes the server's list. Without internet, or while it is
  /// switched off, everything stays on the phone for later.
  Future<void> sync() {
    final running = _running;
    if (running != null) return running;
    final next = _sync();
    _running = next;
    return next.whenComplete(() {
      if (identical(_running, next)) _running = null;
    });
  }

  Future<void> _sync() async {
    final user = _user;
    // The request carries the sign-in of this moment: it must still be the same student.
    bool gone() =>
        !ref.mounted || _user != user || !ref.read(savedOpenProvider);
    while (user != null && !gone()) {
      final sent = Map.fromEntries(_pending().entries.take(_most));
      final dio = ref.read(dioProvider);
      final List<SavedQuestion> list;
      try {
        final res = sent.isEmpty
            ? await dio.get<Map<String, dynamic>>('/saved-questions')
            : await dio.put<Map<String, dynamic>>(
                '/saved-questions',
                data: {
                  'changes': [
                    for (final e in sent.entries)
                      {'question_id': e.key, 'saved': e.value},
                  ],
                },
              );
        list = [for (final q in res.data!['questions'] as List) _question(q)];
      } on DioException {
        return;
      }
      if (gone()) return;
      _askedAt = DateTime.now();
      // What changed while this was on its way is newer than the answer.
      final pending = _pending()..removeWhere((id, saved) => sent[id] == saved);
      final now = state;
      await Future.wait([
        _keepPending(pending),
        _keep([
          for (final q in now)
            if (pending[q.id] ?? false) q,
          for (final q in list)
            if (!pending.containsKey(q.id)) q,
        ]),
      ]);
      if (pending.isEmpty) return;
    }
  }
}

final savedQuestionsProvider =
    NotifierProvider<SavedQuestions, List<SavedQuestion>>(SavedQuestions.new);

/// The quizzes behind the saved questions of a subject.
typedef _Sources = ({
  Map<int, QuizQuestion> questions,
  Set<int> missing,
  Set<int> locked,
});

final _sourcesProvider = FutureProvider.autoDispose.family<_Sources, int>((
  ref,
  subjectId,
) async {
  // As text, so taking out one question does not load the quizzes again.
  final wanted = ref
      .watch(
        savedQuestionsProvider.select(
          (list) => ({
            for (final q in list)
              if (q.subjectId == subjectId) q.quizId,
          }.toList()..sort()).join(','),
        ),
      )
      .split(',');
  final repo = ref.watch(contentRepositoryProvider);
  final premium = ref.watch(premiumActiveProvider);
  final free = ref.watch(freeQuestionsProvider);
  final subject = await ref.watch(subjectProvider(subjectId).future);
  final questions = <int, QuizQuestion>{};
  final missing = <int>{};
  final locked = <int>{};
  await Future.wait([
    // An exam that was removed or hidden is not in the subject: its questions do not show.
    for (final q in subject.quizzes)
      if (wanted.contains('${q.id}'))
        () async {
          final isLocked = q.isPremium && !premium;
          // The free questions of a Premium exam can be saved too.
          final quiz = isLocked && free == 0
              ? null
              : await loadQuiz(
                  repo,
                  '/quizzes/${q.id}${isLocked ? '/trial' : ''}',
                );
          for (final one in quiz?.questions ?? const <QuizQuestion>[]) {
            questions[one.id] = one;
          }
          if (isLocked) {
            locked.add(q.id);
          } else if (quiz == null) {
            missing.add(q.id);
          }
        }(),
  ]);
  return (questions: questions, missing: missing, locked: locked);
});

/// The saved questions of a subject, newest first.
class SavedList {
  const SavedList({
    required this.questions,
    required this.missing,
    required this.locked,
  });
  final List<QuizQuestion> questions;

  /// Questions of exams that are not on the phone, without internet.
  final int missing;

  /// Questions of exams only Premium students can open.
  final int locked;
}

final savedListProvider = Provider.autoDispose
    .family<AsyncValue<SavedList>, int>((ref, subjectId) {
      final saved = [
        for (final q in ref.watch(savedQuestionsProvider))
          if (q.subjectId == subjectId) q,
      ];
      if (saved.isEmpty) {
        return const AsyncData(SavedList(questions: [], missing: 0, locked: 0));
      }
      return ref.watch(_sourcesProvider(subjectId)).whenData((s) {
        final gone = saved.where((q) => !s.questions.containsKey(q.id));
        return SavedList(
          questions: [for (final q in saved) ?s.questions[q.id]],
          missing: gone.where((q) => s.missing.contains(q.quizId)).length,
          locked: gone.where((q) => s.locked.contains(q.quizId)).length,
        );
      });
    });

/// Loads the quizzes that could not be loaded again.
void retrySaved(WidgetRef ref, int subjectId) =>
    ref.invalidate(_sourcesProvider(subjectId));
