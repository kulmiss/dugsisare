import 'dart:convert';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/prefs.dart';
import '../../core/storage/secure_store.dart';
import 'auth_models.dart';
import 'google_auth.dart';

final googleAuthProvider = Provider<GoogleAuth>((ref) => PluginGoogleAuth());

/// Returns the phone model shown to the admin, like "Samsung SM-A155F".
final deviceModelProvider = Provider<Future<String> Function()>(
  (ref) => () async {
    if (defaultTargetPlatform != TargetPlatform.android || kIsWeb) {
      return 'Unknown';
    }
    final a = await DeviceInfoPlugin().androidInfo;
    return '${a.manufacturer} ${a.model}'.trim();
  },
);

sealed class AuthState {
  const AuthState();
}

class SignedOut extends AuthState {
  const SignedOut();
}

class SignedIn extends AuthState {
  const SignedIn(this.user);
  final AppUser user;
}

class AuthController extends Notifier<AuthState> {
  static const _userKey = 'auth_user';

  @override
  AuthState build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(_userKey);
    if (raw == null) return const SignedOut();
    return SignedIn(AppUser.fromJson(jsonDecode(raw) as Map<String, dynamic>));
  }

  Future<String> _deviceId() async {
    final store = ref.read(secureStoreProvider);
    var id = await store.read('device_id');
    if (id == null) {
      id = const Uuid().v4();
      await store.write('device_id', id);
    }
    return id;
  }

  /// Google sign-in, then the server verifies the ID token and returns our token.
  Future<void> signInWithGoogle() async {
    final idToken = await ref.read(googleAuthProvider).getIdToken();
    final dio = ref.read(dioProvider);
    try {
      final res = await dio.post<Map<String, dynamic>>(
        '/auth/google',
        data: {
          'id_token': idToken,
          'device_id': await _deviceId(),
          'device_model': await ref.read(deviceModelProvider)(),
        },
      );
      final body = res.data!;
      await ref
          .read(secureStoreProvider)
          .write('api_token', body['token'] as String);
      final user = AppUser.fromJson(body['user'] as Map<String, dynamic>);
      await ref
          .read(sharedPreferencesProvider)
          .setString(_userKey, jsonEncode(user.toJson()));
      state = SignedIn(user);
      ref.read(analyticsProvider).event('login');
    } on DioException catch (e) {
      throw toApiException(e);
    }
  }

  /// Signs out on this phone. Downloads stay on disk but are locked.
  Future<void> signOut() async {
    try {
      // On a very bad connection the answer can take 45 seconds. Do not keep the student waiting.
      await ref
          .read(dioProvider)
          .post<void>('/auth/logout')
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // Offline or slow is fine: the local token is removed anyway.
    }
    await ref.read(secureStoreProvider).delete('api_token');
    await _clearPersonalData();
    try {
      await ref
          .read(googleAuthProvider)
          .signOut()
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
    state = const SignedOut();
  }

  /// Removes what belongs to this student from the phone, so the next person
  /// who signs in on a shared phone does not see it. Downloads stay (locked).
  Future<void> _clearPersonalData() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(_userKey);
    await ref.read(secureStoreProvider).delete(walletNumberKey);
    for (final k in prefs.getKeys().toList()) {
      if (k.startsWith('progress:') || k.startsWith('notification_history:')) {
        await prefs.remove(k);
      }
    }
  }

  /// Called when the server says our token is no longer valid
  /// (signed out by admin, banned, or account deleted).
  Future<void> forceSignedOut() async {
    await ref.read(secureStoreProvider).delete('api_token');
    await _clearPersonalData();
    state = const SignedOut();
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
