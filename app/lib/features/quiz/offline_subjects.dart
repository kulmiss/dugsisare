import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/storage/prefs.dart';
import '../auth/auth_controller.dart';
import 'quiz_content.dart';
import 'quiz_models.dart';

/// A subject whose quizzes are on the phone, or on their way.
class OfflineSubject {
  const OfflineSubject({
    required this.id,
    required this.name,
    this.icon = 'book',
    this.quizIds = const [],
    this.questions = 0,
    this.bytes = 0,
    this.progress,
    this.failed = false,
  });
  final int id;
  final String name;
  final String icon;
  final List<int> quizIds;
  final int questions;
  final int bytes;

  /// 0 to 1 while it downloads, null otherwise.
  final double? progress;
  final bool failed;
  bool get isSaved => quizIds.isNotEmpty;

  factory OfflineSubject.fromJson(Map<String, dynamic> j) => OfflineSubject(
    id: j['id'] as int,
    name: j['name'] as String,
    icon: j['icon'] as String,
    quizIds: (j['quiz_ids'] as List).cast<int>(),
    questions: j['questions'] as int,
    bytes: j['bytes'] as int,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'icon': icon,
    'quiz_ids': quizIds,
    'questions': questions,
    'bytes': bytes,
  };

  OfflineSubject busy(double? progress, {bool failed = false}) =>
      OfflineSubject(
        id: id,
        name: name,
        icon: icon,
        quizIds: quizIds,
        questions: questions,
        bytes: bytes,
        progress: progress,
        failed: failed,
      );
}

/// "Download for offline": every quiz of a subject with its pictures. Topics and My
/// mistakes use the same copies.
class OfflineSubjects extends Notifier<Map<int, OfflineSubject>> {
  late String _key;

  @override
  Map<int, OfflineSubject> build() {
    final auth = ref.watch(authControllerProvider);
    _key = 'offline_subjects:${auth is SignedIn ? auth.user.id : 0}';
    final raw = ref.read(sharedPreferencesProvider).getString(_key);
    if (raw == null) return const {};
    try {
      return {
        for (final j in jsonDecode(raw) as List)
          (j as Map<String, dynamic>)['id'] as int: OfflineSubject.fromJson(j),
      };
    } catch (_) {
      return const {};
    }
  }

  Future<void> _save() => ref
      .read(sharedPreferencesProvider)
      .setString(
        _key,
        jsonEncode([
          for (final s in state.values)
            if (s.isSaved) s.toJson(),
        ]),
      );

  void _put(OfflineSubject s) => state = {...state, s.id: s};

  /// Downloads every quiz the student can open. Also brings a saved subject up to date.
  Future<void> download(SubjectDetail subject) async {
    final before = state[subject.id];
    if (before?.progress != null) return;
    final key = _key;
    // Another student signed in meanwhile: this work is not theirs.
    bool gone() => !ref.mounted || key != _key;
    final start = OfflineSubject(
      id: subject.id,
      name: subject.name,
      icon: subject.icon,
      quizIds: before?.quizIds ?? const [],
      questions: before?.questions ?? 0,
      bytes: before?.bytes ?? 0,
    );
    _put(start.busy(0));
    final repo = ref.read(contentRepositoryProvider);
    final pictures = ref.read(quizPicturesProvider);
    try {
      final res = await ref
          .read(dioProvider)
          .get<Map<String, dynamic>>('/subjects/${subject.id}/offline');
      final ids = (res.data!['quiz_ids'] as List).cast<int>();
      var questions = 0;
      var bytes = 0;
      for (final (i, id) in ids.indexed) {
        final fresh = await repo.fetch('/quizzes/$id');
        final quiz = QuizData.fromJson(fresh.data);
        questions += quiz.questions.length;
        bytes += fresh.raw.length;
        for (final (n, q) in quiz.questions.indexed) {
          final image = q.image;
          if (image == null) continue;
          if (!pictures.has(image)) await pictures.load(image);
          bytes += image.size;
          if (gone()) return;
          _put(start.busy((i + (n + 1) / quiz.questions.length) / ids.length));
        }
        if (gone()) return;
        _put(start.busy((i + 1) / ids.length));
      }
      _put(
        OfflineSubject(
          id: subject.id,
          name: subject.name,
          icon: subject.icon,
          quizIds: ids,
          questions: questions,
          bytes: bytes,
        ),
      );
      await _save();
    } catch (e) {
      if (gone()) return;
      assert(e is ApiException || e is DioException, '$e');
      _put(start.busy(null, failed: true));
    }
  }

  /// A new exam came to a saved subject: fetch it too, without a word.
  void topUp(SubjectDetail subject, {required bool premium}) {
    final saved = state[subject.id];
    if (saved == null || !saved.isSaved || saved.progress != null) return;
    final missing = subject
        .openQuizzes(premium: premium)
        .any((q) => !saved.quizIds.contains(q.id));
    if (missing && !saved.failed) unawaited(download(subject));
  }

  Future<void> delete(int subjectId) async {
    final s = state[subjectId];
    if (s == null) return;
    final repo = ref.read(contentRepositoryProvider);
    state = {...state}..remove(subjectId);
    await _save();
    for (final id in s.quizIds) {
      final copy = repo.saved('/quizzes/$id');
      if (copy != null) {
        try {
          ref
              .read(quizPicturesProvider)
              .delete(QuizData.fromJson(copy.data).questions);
        } catch (_) {
          // A damaged copy has no pictures to find.
        }
      }
      await repo.store.remove('/quizzes/$id');
    }
  }
}

final offlineSubjectsProvider =
    NotifierProvider<OfflineSubjects, Map<int, OfflineSubject>>(
      OfflineSubjects.new,
    );
