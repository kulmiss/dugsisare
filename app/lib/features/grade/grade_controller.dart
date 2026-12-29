import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/storage/prefs.dart';
import '../auth/auth_controller.dart';
import '../progress/progress_repository.dart';

/// The grade the student picked, or null before they pick. Kept on the phone, so it
/// works offline and before sign-in. The server gets a copy for the study plan.
class GradeChoiceController extends Notifier<int?> {
  static const _key = 'grade_id';
  static const _unsentKey = 'grade_unsent';
  bool _sending = false;

  @override
  int? build() {
    ref.listen(authControllerProvider, (prev, next) {
      if (next is SignedIn && prev is! SignedIn) _signedIn(next.user.gradeId);
      if (next is SignedOut && prev is SignedIn) {
        // The next student on this phone must not get this one's change.
        unawaited(ref.read(sharedPreferencesProvider).remove(_unsentKey));
      }
    });
    Future.microtask(_send);
    return ref.read(sharedPreferencesProvider).getInt(_key);
  }

  Future<void> pick(int gradeId) async {
    state = gradeId;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_key, gradeId);
    await prefs.setBool(_unsentKey, true);
    await _send();
  }

  /// A grade picked just before sign-in is the newest choice. Otherwise the account knows best.
  Future<void> _signedIn(int? onServer) async {
    final prefs = ref.read(sharedPreferencesProvider);
    final unsent = prefs.getBool(_unsentKey) ?? false;
    if (onServer != null && !unsent) {
      state = onServer;
      await prefs.setInt(_key, onServer);
    } else if (state != null) {
      await prefs.setBool(_unsentKey, true);
      await _send();
    }
  }

  /// Offline: tried again at the next start or sign-in.
  Future<void> _send() async {
    if (_sending || !ref.mounted) return;
    _sending = true;
    final prefs = ref.read(sharedPreferencesProvider);
    try {
      // Again if another grade was picked while this one was on its way.
      while (ref.mounted &&
          state != null &&
          (prefs.getBool(_unsentKey) ?? false) &&
          ref.read(authControllerProvider) is SignedIn) {
        final id = state!;
        try {
          await ref
              .read(dioProvider)
              .put<void>('/me/grade', data: {'grade_id': id});
        } on DioException catch (e) {
          // 422: the admin removed this grade. Asking again would not help.
          if (e.response?.statusCode != 422) return;
        }
        if (!ref.mounted) return;
        if (state == id) {
          await prefs.remove(_unsentKey);
          if (!ref.mounted) return;
          ref.invalidate(progressProvider);
          ref.invalidate(studyPlanProvider);
        }
      }
    } finally {
      _sending = false;
    }
  }
}

final gradeChoiceProvider = NotifierProvider<GradeChoiceController, int?>(
  GradeChoiceController.new,
);
