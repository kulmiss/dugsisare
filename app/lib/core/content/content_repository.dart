import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/grade/grade_controller.dart';
import '../../features/progress/progress_models.dart';
import '../../features/quiz/quiz_models.dart';
import '../api/api_client.dart';
import '../files/download_manager.dart' show filesDirProvider;
import '../storage/prefs.dart';
import 'cache_store.dart';
import 'models.dart';

/// Loads lists from the server and keeps the last copy, so the app works offline.
class ContentRepository {
  ContentRepository(this._dio, SharedPreferences prefs, {Directory? dir})
    : store = CacheStore(prefs, dir);
  final Dio _dio;

  /// The copies on the phone.
  final CacheStore store;

  Future<Map<String, dynamic>> _getCached(String path) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(path);
      final data = res.data!;
      await store.write(path, jsonEncode(data));
      return data;
    } on DioException catch (e) {
      final copy = saved(path);
      // A 4xx about this user (sign-in, premium) must reach the UI; network and server errors use the copy.
      final error = toApiException(e);
      if (copy != null && !error.refused) return copy.data;
      throw error;
    }
  }

  Map<String, dynamic>? _saved(String path) => saved(path)?.data;

  /// Exams, books and quizzes made by "dugsi:demo-data" say so at the end of their title.
  static final _sample = RegExp(r'"title":"[^"]*\(sample\)');

  /// The last copy kept on the phone, or null if there is none or it is damaged. A copy
  /// with sample exams is from before the real ones came: nothing in it is worth showing.
  ({Map<String, dynamic> data, String raw})? saved(String path) {
    final raw = store.read(path);
    if (raw == null || _sample.hasMatch(raw)) return null;
    try {
      return (data: jsonDecode(raw) as Map<String, dynamic>, raw: raw);
    } catch (_) {
      return null;
    }
  }

  /// Always asks the server, then keeps the answer as the new copy.
  /// Sends the ETag of the saved copy; "304 Not Modified" means the copy is still right,
  /// so a check costs a few bytes instead of the whole list. With [ignoreCopy] the whole
  /// list is sent: for a copy this version of the app cannot read.
  Future<({Map<String, dynamic> data, String raw})> fetch(
    String path, {
    bool ignoreCopy = false,
  }) async {
    final copy = ignoreCopy ? null : saved(path);
    final etag = copy == null ? null : store.etag(path);
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        path,
        options: Options(
          headers: {'If-None-Match': ?etag},
          validateStatus: (s) => s != null && s >= 200 && s < 300 || s == 304,
        ),
      );
      if (res.statusCode == 304) {
        if (copy != null) return copy;
        throw ApiException('not_modified_without_copy', 304);
      }
      final data = res.data!;
      final raw = jsonEncode(data);
      // Same answer as last time: no need to write it again.
      if (store.read(path) != raw) await store.write(path, raw);
      await store.setEtag(path, res.headers.value('etag'));
      return (data: data, raw: raw);
    } on DioException catch (e) {
      final error = toApiException(e);
      // Removed on the server: without this the copy would show first every time.
      if (error.refused && error.status == 404) await store.remove(path);
      throw error;
    }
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
}

final contentRepositoryProvider = Provider<ContentRepository>(
  (ref) => ContentRepository(
    ref.watch(dioProvider),
    ref.watch(sharedPreferencesProvider),
    dir: _filesDir(ref),
  ),
);

/// Null only in tests that do not set one: then everything is kept in the preferences.
Directory? _filesDir(Ref ref) {
  try {
    return ref.watch(filesDirProvider);
  } catch (_) {
    return null;
  }
}

/// Shows the copy saved on the phone at once, then checks the server in the
/// background and updates the screen only if something changed.
/// With no saved copy (first open) it waits for the server.
abstract class CachedController<T> extends AsyncNotifier<T> {
  String get path;
  T parse(Map<String, dynamic> json);

  /// Used when there is no copy and the server cannot be reached. Null shows an error.
  T? get fallback => null;

  /// Check the server again when the app comes back to the front.
  bool get refreshOnResume => false;

  /// The server's "no" (sign in, Premium ended, removed) replaces the copy on screen.
  /// Network and server trouble never does.
  bool get refusalReplacesCopy => false;

  /// Coming back sooner than this after the last check does not ask again.
  @visibleForTesting
  static Duration resumeGap = const Duration(seconds: 30);

  String? _raw;
  DateTime? _lastChecked;
  int _generation = 0;

  @override
  FutureOr<T> build() {
    final repo = ref.watch(contentRepositoryProvider);
    final gen = ++_generation;
    _inFlight = null; // its answer belongs to the build before this one
    if (refreshOnResume) {
      final lifecycle = AppLifecycleListener(
        onResume: () => revalidate(minGap: resumeGap),
      );
      ref.onDispose(lifecycle.dispose);
    }
    final saved = repo.saved(path);
    if (saved != null) {
      try {
        final value = parse(saved.data);
        _raw = saved.raw;
        Future.microtask(() => _check(gen, quiet: true));
        return value;
      } catch (_) {
        // A damaged copy, or one from an older version of the app: ask the server.
      }
    }
    return _first(repo, gen);
  }

  /// Only when no copy can be shown, so any copy there is, is not usable.
  Future<T> _first(ContentRepository repo, int gen) async {
    try {
      final fresh = await repo.fetch(path, ignoreCopy: true);
      if (gen == _generation) {
        _raw = fresh.raw;
        _lastChecked = DateTime.now();
      }
      return parse(fresh.data);
    } catch (e) {
      final f = fallback;
      if (f != null) return f;
      rethrow;
    }
  }

  /// Background check. Keeps what is shown if the server cannot be reached.
  Future<void> revalidate({Duration minGap = Duration.zero}) async {
    final last = _lastChecked;
    if (last != null && DateTime.now().difference(last) < minGap) return;
    await _check(_generation, quiet: true);
  }

  /// Pull to refresh: asks the server now. Errors show only if nothing is on screen yet.
  Future<void> reload() => _check(_generation, quiet: false);

  Future<void>? _inFlight;

  /// One request at a time: a second call while one runs waits for it.
  Future<void> _check(int gen, {required bool quiet}) {
    final running = _inFlight;
    if (running != null) return running;
    final next = _checkNow(gen, quiet: quiet);
    _inFlight = next;
    return next.whenComplete(() {
      if (identical(_inFlight, next)) _inFlight = null;
    });
  }

  Future<void> _checkNow(int gen, {required bool quiet}) async {
    if (!ref.mounted || gen != _generation) return;
    _lastChecked = DateTime.now();
    try {
      final fresh = await ref.read(contentRepositoryProvider).fetch(path);
      if (!ref.mounted || gen != _generation) return;
      if (fresh.raw == _raw && state.hasValue) return;
      final value = parse(fresh.data);
      _raw = fresh.raw;
      state = AsyncData(value);
    } catch (e, st) {
      if (!ref.mounted || gen != _generation) return;
      if (e is ApiException && e.refused && refusalReplacesCopy ||
          !quiet && !state.hasValue) {
        state = AsyncError(e, st);
      }
    }
  }
}

class CatalogController extends CachedController<Catalog> {
  @override
  String get path => '/catalog';
  @override
  bool get refreshOnResume => true;
  @override
  Catalog parse(Map<String, dynamic> json) => Catalog.fromJson(json);
}

class SubjectController extends CachedController<SubjectDetail> {
  SubjectController(this.id);
  final int id;
  @override
  String get path => '/subjects/$id';
  @override
  bool get refusalReplacesCopy => true;
  @override
  SubjectDetail parse(Map<String, dynamic> json) =>
      SubjectDetail.fromJson(json);
}

/// Quizzes are kept after the first open: they open at once and work offline. The check
/// in the background brings a corrected question while the student is on the start page.
class QuizController extends CachedController<QuizData> {
  QuizController(this.id);
  final int id;
  @override
  String get path => '/quizzes/$id';
  @override
  bool get refusalReplacesCopy => true;
  @override
  QuizData parse(Map<String, dynamic> json) => QuizData.fromJson(json);
}

/// The free questions of a Premium exam quiz, for a student without Premium.
class QuizTrialController extends QuizController {
  QuizTrialController(super.id);
  @override
  String get path => '/quizzes/$id/trial';
}

class ConfigController extends CachedController<AppConfig> {
  DateTime? _lastEvent;

  @override
  FutureOr<AppConfig> build() {
    // The server said something is switched off: fetch the switches now.
    // Many refusals in a row (a queue of downloads) ask once, not once each.
    final sub = ref.watch(featureOffEventsProvider).stream.listen((_) {
      final now = DateTime.now();
      final last = _lastEvent;
      if (last != null && now.difference(last) < const Duration(seconds: 5)) {
        return;
      }
      _lastEvent = now;
      revalidate();
    });
    ref.onDispose(sub.cancel);
    return super.build();
  }

  @override
  String get path => '/config';
  @override
  bool get refreshOnResume => true;
  @override
  AppConfig get fallback => AppConfig.fallback;
  @override
  AppConfig parse(Map<String, dynamic> json) => AppConfig.fromJson(json);
}

/// Subjects as the server last sent them. Screens use [visibleCatalogProvider].
final catalogProvider = AsyncNotifierProvider<CatalogController, Catalog>(
  CatalogController.new,
);

/// The student's grade, without anything the admin has switched off.
final visibleCatalogProvider = Provider<AsyncValue<Catalog>>((ref) {
  final f = ref.watch(featuresProvider);
  final picked = ref.watch(gradeChoiceProvider);
  return ref
      .watch(catalogProvider)
      .whenData((c) => c.visible(f).forGrade(picked));
});

/// The grade on screen: the one picked, or the default. Null until the list is loaded.
final currentGradeIdProvider = Provider<int?>(
  (ref) => ref.watch(visibleCatalogProvider).value?.grade?.id,
);

/// Whether something of this subject belongs to a grade that is not on screen. Uses the
/// whole list: a switched-off kind must not make another grade's file look unknown.
final isOtherGradeProvider = Provider<bool Function(int subjectId)>((ref) {
  final onScreen =
      ref.watch(currentGradeIdProvider) ?? ref.watch(gradeChoiceProvider);
  final catalog = ref.watch(catalogProvider).value?.forGrade(onScreen);
  return (id) => catalog?.isOtherGrade(id) ?? false;
});

/// The national exam of the student's grade. Without a date: this grade has none.
/// Null when there is no grade to show, so nobody counts down to another grade's exam.
final examProvider = Provider<ExamCountdown?>((ref) {
  final catalog = ref.watch(visibleCatalogProvider).value;
  if (catalog != null && catalog.grade == null) return null;
  return catalog?.grade?.exam ?? ref.watch(configProvider).value?.exam;
});

/// Opened again each time the subject screen opens, so its list is checked in the background.
final subjectProvider = AsyncNotifierProvider.autoDispose
    .family<SubjectController, SubjectDetail, int>(SubjectController.new);

/// Checked again each time the quiz opens (and a failed load is not remembered).
final quizProvider = AsyncNotifierProvider.autoDispose
    .family<QuizController, QuizData, int>(QuizController.new);

final quizTrialProvider = AsyncNotifierProvider.autoDispose
    .family<QuizTrialController, QuizData, int>(QuizTrialController.new);

/// Keeps the subject pages of the student's grade up to date on the phone, so the first
/// tap on a subject opens it at once, with what the server has now. Runs at the start of
/// the app and when the list of subjects or their counts change. About 1 KB for a new
/// page and a few bytes for an unchanged one, one after another, missing pages first.
/// Waits a moment first: what the first screen needs goes before it.
final subjectPrefetchProvider = Provider<void>((ref) {
  final repo = ref.watch(contentRepositoryProvider);
  // The counts are in it only to run again when they change.
  final subjects = ref.watch(
    visibleCatalogProvider.select(
      (c) => c.value?.subjects
          .map((s) => '${s.id}:${s.allExamCount}:${s.bookCount}:${s.quizCount}')
          .join(','),
    ),
  );
  if (subjects == null || subjects.isEmpty) return;
  final timer = Timer(const Duration(seconds: 1), () async {
    final paths = [
      for (final s in subjects.split(',')) '/subjects/${s.split(':').first}',
    ];
    final missing = paths.where((p) => repo.saved(p) == null).toSet();
    for (final path in [
      ...missing,
      ...paths.where((p) => !missing.contains(p)),
    ]) {
      try {
        await repo.fetch(path);
      } on ApiException catch (e) {
        // One removed subject does not stop the rest. Offline or a busy server does:
        // the page loads when it is opened, as before.
        if (e.status != 404) return;
      }
      if (!ref.mounted) return;
    }
  });
  ref.onDispose(timer.cancel);
});

final configProvider = AsyncNotifierProvider<ConfigController, AppConfig>(
  ConfigController.new,
);

/// What the admin has switched on. All on until the server says otherwise.
final featuresProvider = Provider<AppFeatures>(
  (ref) => ref.watch(
    configProvider.select((c) => c.value?.features ?? const AppFeatures()),
  ),
);

/// Which sections are for Premium students only.
final accessProvider = Provider<AppAccess>(
  (ref) => ref.watch(configProvider).value?.access ?? const AppAccess(),
);

/// How many questions of a Premium exam quiz are free to try.
final freeQuestionsProvider = Provider<int>(
  (ref) => ref.watch(configProvider).value?.freeQuestions ?? 0,
);
