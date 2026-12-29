import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/api_client.dart';
import '../../core/storage/prefs.dart';
import '../auth/auth_controller.dart';

/// A notification the server sent to this student before.
class PastNotification {
  const PastNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.data,
    required this.sentAt,
  });

  final int id;
  final String title;
  final String body;

  /// Same as in the notification itself: says what a tap opens.
  final Map<String, dynamic> data;
  final DateTime sentAt;

  factory PastNotification.fromJson(Map<String, dynamic> j) => PastNotification(
    id: j['id'] as int,
    title: j['title'] as String,
    body: j['body'] as String,
    data: j['data'] as Map<String, dynamic>,
    sentAt: DateTime.parse(j['sent_at'] as String),
  );
}

/// The list lives on the server. The last copy is kept per student for offline use.
class NotificationHistoryRepository {
  NotificationHistoryRepository(this._dio, this._prefs, this._userId);
  final Dio _dio;
  final SharedPreferences _prefs;
  final int _userId;

  String get _cacheKey => 'notification_history:$_userId';
  String get _seenKey => 'notifications_seen:$_userId';

  static List<PastNotification> _parse(Map<String, dynamic> j) => [
    for (final n in j['notifications'] as List)
      PastNotification.fromJson(n as Map<String, dynamic>),
  ];

  List<PastNotification>? saved() {
    final raw = _prefs.getString(_cacheKey);
    if (raw == null) return null;
    try {
      return _parse(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Newest first. Offline: the saved copy, if there is one.
  Future<List<PastNotification>> load() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/notifications/history',
      );
      final list = _parse(res.data!);
      await _prefs.setString(_cacheKey, jsonEncode(res.data));
      return list;
    } on DioException catch (e) {
      final copy = saved();
      if (copy != null && e.response?.statusCode != 401) return copy;
      throw toApiException(e);
    }
  }

  /// The newest notification the student has seen in the list on this phone.
  int get seenId => _prefs.getInt(_seenKey) ?? 0;
  Future<void> setSeenId(int id) => _prefs.setInt(_seenKey, id);
}

/// Null when nobody is signed in: the list belongs to an account.
final notificationHistoryRepositoryProvider =
    Provider<NotificationHistoryRepository?>((ref) {
      final userId = ref.watch(
        authControllerProvider.select((a) => a is SignedIn ? a.user.id : null),
      );
      return userId == null
          ? null
          : NotificationHistoryRepository(
              ref.watch(dioProvider),
              ref.watch(sharedPreferencesProvider),
              userId,
            );
    });

final notificationHistoryProvider = FutureProvider<List<PastNotification>>((
  ref,
) async {
  final repo = ref.watch(notificationHistoryRepositoryProvider);
  if (repo == null) return const [];
  // Notifications that arrived while the app was closed or in the background.
  final loadedAt = DateTime.now();
  final lifecycle = AppLifecycleListener(
    onResume: () {
      if (DateTime.now().difference(loadedAt) > const Duration(seconds: 30)) {
        ref.invalidateSelf();
      }
    },
  );
  ref.onDispose(lifecycle.dispose);
  return repo.load();
});

/// Up to which notification the student has seen the list.
class SeenNotifications extends Notifier<int> {
  @override
  int build() => ref.watch(notificationHistoryRepositoryProvider)?.seenId ?? 0;

  void markSeen(List<PastNotification> list) {
    if (list.isEmpty || list.first.id <= state) return;
    state = list.first.id;
    final repo = ref.read(notificationHistoryRepositoryProvider);
    if (repo != null) unawaited(repo.setSeenId(state));
  }
}

final seenNotificationsProvider = NotifierProvider<SeenNotifications, int>(
  SeenNotifications.new,
);

/// The red dot on the bell.
final hasNewNotificationProvider = Provider<bool>((ref) {
  final list =
      ref.watch(notificationHistoryProvider).value ??
      ref.watch(notificationHistoryRepositoryProvider)?.saved();
  return list != null &&
      list.isNotEmpty &&
      list.first.id > ref.watch(seenNotificationsProvider);
});
