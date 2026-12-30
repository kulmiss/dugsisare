import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_controller.dart';
import '../../features/auth/auth_models.dart';
import '../api/api_client.dart';
import '../storage/prefs.dart';

/// Something the student picked about themselves, or null before they pick. Kept on the
/// phone, so it works offline and before sign-in. The server gets a copy at sign-in,
/// for a new phone and for the admin.
abstract class SyncedChoice<T extends Object> extends Notifier<T?> {
  /// The name in the phone's storage and in the request: "grade_id".
  String get key;

  /// Set while the server does not have the newest choice yet.
  String get unsentKey;

  /// Where the choice is sent: "/me/grade".
  String get path;

  /// What the account had at sign-in.
  T? ofUser(AppUser user);

  /// True for something about the person: the next student on this phone must not get it.
  bool get forgetAtSignOut => false;

  bool _sending = false;

  @override
  T? build() {
    ref.listen(authControllerProvider, (prev, next) {
      if (next is SignedIn && prev is! SignedIn) _signedIn(ofUser(next.user));
      if (next is SignedOut && prev is SignedIn) {
        final prefs = ref.read(sharedPreferencesProvider);
        // The next student on this phone must not get this one's change.
        unawaited(prefs.remove(unsentKey));
        if (forgetAtSignOut) {
          state = null;
          unawaited(prefs.remove(key));
        }
      }
    });
    Future.microtask(_send);
    return ref.read(sharedPreferencesProvider).get(key) as T?;
  }

  Future<void> _save(T value) {
    final prefs = ref.read(sharedPreferencesProvider);
    return value is int
        ? prefs.setInt(key, value)
        : prefs.setString(key, value as String);
  }

  Future<void> pick(T value) async {
    state = value;
    await _save(value);
    await ref.read(sharedPreferencesProvider).setBool(unsentKey, true);
    await _send();
  }

  /// A choice made just before sign-in is the newest. Otherwise the account knows best.
  Future<void> _signedIn(T? onServer) async {
    final prefs = ref.read(sharedPreferencesProvider);
    final unsent = prefs.getBool(unsentKey) ?? false;
    if (onServer != null && !unsent) {
      state = onServer;
      await _save(onServer);
    } else if (state != null) {
      await prefs.setBool(unsentKey, true);
      await _send();
    }
  }

  int? get _studentId => switch (ref.read(authControllerProvider)) {
    SignedIn(:final user) => user.id,
    _ => null,
  };

  /// Offline: tried again at the next start or sign-in.
  Future<void> _send() async {
    if (_sending || !ref.mounted) return;
    _sending = true;
    final prefs = ref.read(sharedPreferencesProvider);
    try {
      // Again if something else was picked while this one was on its way.
      while (ref.mounted &&
          state != null &&
          (prefs.getBool(unsentKey) ?? false) &&
          _studentId != null) {
        final value = state!;
        final student = _studentId;
        try {
          await ref.read(dioProvider).put<void>(path, data: {key: value});
        } on DioException catch (e) {
          // 422: the server does not have this one (any more). Asking again would not help.
          if (e.response?.statusCode != 422) return;
        }
        if (!ref.mounted) return;
        // Another student signed in meanwhile: their account does not have it yet.
        if (state == value && _studentId == student) {
          await prefs.remove(unsentKey);
        }
      }
    } finally {
      _sending = false;
    }
  }
}
