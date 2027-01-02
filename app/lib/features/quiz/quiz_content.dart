import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/files/download_manager.dart' show filesDirProvider;
import '../premium/premium_access.dart';
import 'quiz_models.dart';

/// Pictures of questions. Kept on the phone by what is in them, so a corrected picture
/// is a new file and an unchanged one is never fetched twice.
class QuizPictures {
  QuizPictures(this._ref);
  final Ref _ref;
  final _running = <String, Future<Uint8List>>{};

  File _file(QuizImage i) => File(
    '${_ref.read(filesDirProvider).path}/quiz_images/${i.sha256.replaceAll(RegExp('[^0-9a-zA-Z]'), '')}',
  );

  bool has(QuizImage i) => _file(i).existsSync();

  Future<Uint8List> load(QuizImage i) =>
      _running[i.sha256] ??= _load(i).whenComplete(() {
        _running.remove(i.sha256);
      });

  Future<Uint8List> _load(QuizImage i) async {
    final file = _file(i);
    if (file.existsSync()) return file.readAsBytesSync();
    final Uint8List bytes;
    try {
      final res = await _ref
          .read(dioProvider)
          .get<List<int>>(
            i.path,
            options: Options(responseType: ResponseType.bytes),
          );
      bytes = Uint8List.fromList(res.data!);
    } on DioException catch (e) {
      throw toApiException(e);
    }
    if (sha256.convert(bytes).toString() != i.sha256) {
      throw ApiException('damaged');
    }
    try {
      file.parent.createSync(recursive: true);
      File('${file.path}.tmp')
        ..writeAsBytesSync(bytes)
        ..renameSync(file.path);
    } on FileSystemException {
      // The phone is full: shown this time, fetched again the next.
    }
    return bytes;
  }

  /// Fetches the pictures of a quiz before the student gets to them. Stops at the first
  /// problem: the question itself tries again.
  Future<void> prefetch(Iterable<QuizQuestion> questions) async {
    try {
      for (final q in questions) {
        final i = q.image;
        if (i != null && !has(i)) await load(i);
      }
    } catch (_) {}
  }

  void delete(Iterable<QuizQuestion> questions) {
    for (final q in questions) {
      final i = q.image;
      if (i != null && has(i)) _file(i).deleteSync();
    }
  }
}

final quizPicturesProvider = Provider<QuizPictures>(QuizPictures.new);

final quizPictureProvider = FutureProvider.autoDispose
    .family<Uint8List, ({String path, String sha256, int size})>((ref, i) {
      return ref
          .watch(quizPicturesProvider)
          .load(QuizImage(path: i.path, sha256: i.sha256, size: i.size));
    });

/// Every question of a subject that this student can open, from the exams of every year,
/// newest exam first. Topics and My mistakes pick theirs from it, so both also work
/// without internet once the quizzes are on the phone.
class SubjectQuestions {
  const SubjectQuestions({
    required this.questions,
    required this.missing,
    required this.locked,
  });
  final List<QuizQuestion> questions;

  /// Exams that could not be loaded (no internet, not saved on the phone).
  final int missing;

  /// Exams only Premium students can open.
  final int locked;

  List<QuizQuestion> ofTopic(String topic) =>
      questions.where((q) => q.topic == topic).toList();

  /// In the order of [ids]. Questions that are gone are left out.
  List<QuizQuestion> withIds(List<int> ids) {
    final byId = {for (final q in questions) q.id: q};
    return [for (final id in ids) ?byId[id]];
  }
}

/// A quiz from the phone, or else from the server. Null when neither has it.
Future<QuizData?> loadQuiz(ContentRepository repo, String path) async {
  final copy = repo.saved(path);
  if (copy != null) {
    try {
      final data = QuizData.fromJson(copy.data);
      // A corrected question is there the next time.
      unawaited(repo.fetch(path).then((_) {}, onError: (_) {}));
      return data;
    } catch (_) {
      // A damaged copy: ask the server.
    }
  }
  try {
    final fresh = await repo.fetch(path, ignoreCopy: true);
    return QuizData.fromJson(fresh.data);
  } on ApiException {
    return null;
  }
}

final subjectQuestionsProvider = FutureProvider.autoDispose
    .family<SubjectQuestions, int>((ref, subjectId) async {
      final repo = ref.watch(contentRepositoryProvider);
      final premium = ref.watch(premiumActiveProvider);
      final SubjectDetail subject = await ref.watch(
        subjectProvider(subjectId).future,
      );
      final open = subject.openQuizzes(premium: premium);

      // All at once: waiting for them one by one is slow on a slow connection.
      final loaded = await Future.wait(
        open.map((q) => loadQuiz(repo, '/quizzes/${q.id}')),
      );
      return SubjectQuestions(
        questions: [for (final q in loaded) ...?q?.questions],
        missing: loaded.where((q) => q == null).length,
        locked: subject.quizzes.length - open.length,
      );
    });
