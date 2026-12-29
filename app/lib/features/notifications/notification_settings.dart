import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/content/content_repository.dart';
import '../../core/storage/prefs.dart';
import '../auth/auth_controller.dart';
import 'push_service.dart';

/// Firebase topics the app joins. The server sends to these.
abstract final class PushTopics {
  static String newContent(int gradeId) => 'new_content_grade_$gradeId';
  static String newQuizzes(int gradeId) => 'new_quizzes_grade_$gradeId';
  static const announcements = 'announcements';
}

class NotificationSettings {
  const NotificationSettings({
    this.newContent = true,
    this.newQuizzes = true,
    this.dailyReminder = true,
    this.streak = true,
    this.reminderTime = '19:00',
  });

  final bool newContent;
  final bool newQuizzes;
  final bool dailyReminder;
  final bool streak;

  /// "HH:MM", Somalia time.
  final String reminderTime;

  (int, int) get reminderHourMinute {
    final p = reminderTime.split(':');
    return (int.tryParse(p.first) ?? 19, int.tryParse(p.last) ?? 0);
  }

  NotificationSettings copyWith({
    bool? newContent,
    bool? newQuizzes,
    bool? dailyReminder,
    bool? streak,
    String? reminderTime,
  }) => NotificationSettings(
    newContent: newContent ?? this.newContent,
    newQuizzes: newQuizzes ?? this.newQuizzes,
    dailyReminder: dailyReminder ?? this.dailyReminder,
    streak: streak ?? this.streak,
    reminderTime: reminderTime ?? this.reminderTime,
  );

  Map<String, dynamic> toJson() => {
    'new_content': newContent,
    'new_quizzes': newQuizzes,
    'daily_reminder': dailyReminder,
    'streak': streak,
    'reminder_time': reminderTime,
  };

  factory NotificationSettings.fromJson(Map<String, dynamic> j) =>
      NotificationSettings(
        newContent: (j['new_content'] as bool?) ?? true,
        newQuizzes: (j['new_quizzes'] as bool?) ?? true,
        dailyReminder: (j['daily_reminder'] as bool?) ?? true,
        streak: (j['streak'] as bool?) ?? true,
        reminderTime: (j['reminder_time'] as String?) ?? '19:00',
      );
}

String formatReminderTime(String hhmm) {
  final p = hhmm.split(':');
  final h = int.tryParse(p.first) ?? 19;
  final m = int.tryParse(p.length > 1 ? p[1] : '0') ?? 0;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
}

/// The student's notification choices. Saved on the server (it sends the personal
/// reminders) and on the phone, which joins or leaves the Firebase topics.
class NotificationSettingsController extends Notifier<NotificationSettings> {
  static const _key = 'notification_settings';

  /// The grade whose topics this phone has joined.
  static const _topicsGradeKey = 'topics_grade';
  StreamSubscription<String>? _tokenSub;

  @override
  NotificationSettings build() {
    ref.onDispose(() => _tokenSub?.cancel());
    ref.listen(authControllerProvider, (prev, next) {
      if (next is SignedIn && prev is! SignedIn) unawaited(register());
      if (next is SignedOut && prev is SignedIn) _leaveTopics();
    });
    ref.listen(currentGradeIdProvider, (_, next) {
      if (next != null && ref.read(authControllerProvider) is SignedIn) {
        _syncTopics();
      }
    });
    final raw = ref.read(sharedPreferencesProvider).getString(_key);
    if (ref.read(authControllerProvider) is SignedIn) {
      Future.microtask(register);
    }
    if (raw == null) return const NotificationSettings();
    try {
      return NotificationSettings.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return const NotificationSettings();
    }
  }

  PushService get _push => ref.read(pushServiceProvider);

  /// Asks for permission, sends this phone's push token, loads the saved choices
  /// and joins the matching topics. Safe to call often.
  Future<void> register() async {
    if (!ref.mounted || ref.read(authControllerProvider) is! SignedIn) return;
    final dio = ref.read(dioProvider);
    try {
      final changes = _changes;
      final res = await dio.get<Map<String, dynamic>>('/notifications');
      if (!ref.mounted) return;
      // A switch changed meanwhile is newer than this answer.
      if (changes == _changes && _onServer == null) {
        await _save(NotificationSettings.fromJson(res.data!));
      }
    } on DioException {
      // Offline: keep the saved choices.
    }
    if (!ref.mounted || !await _push.start()) return;
    await _push.requestPermission();
    await _sendToken(await _push.token());
    _tokenSub ??= _push.onTokenRefresh.listen(_sendToken);
    _syncTopics();
  }

  Future<void> _sendToken(String? token) async {
    if (token == null || !ref.mounted) return;
    if (ref.read(authControllerProvider) is! SignedIn) return;
    try {
      await ref
          .read(dioProvider)
          .put<void>('/push-token', data: {'token': token});
    } on DioException {
      // Next start tries again.
    }
  }

  /// Never waited for: Firebase keeps a topic change and gives no answer until the phone
  /// reaches its servers, which can take hours. It does them in the order they were asked.
  void _syncTopics() {
    final s = state;
    unawaited(_push.subscribe(PushTopics.announcements));
    final grade = ref.read(currentGradeIdProvider);
    if (grade == null) return; // the list is still loading: runs again after it
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getInt(_topicsGradeKey) != grade) {
      _leaveGradeTopics();
      unawaited(prefs.setInt(_topicsGradeKey, grade));
    }
    unawaited(
      (s.newContent ? _push.subscribe : _push.unsubscribe)(
        PushTopics.newContent(grade),
      ),
    );
    unawaited(
      (s.newQuizzes ? _push.subscribe : _push.unsubscribe)(
        PushTopics.newQuizzes(grade),
      ),
    );
  }

  void _leaveGradeTopics() {
    final prefs = ref.read(sharedPreferencesProvider);
    final joined = prefs.getInt(_topicsGradeKey);
    unawaited(prefs.remove(_topicsGradeKey));
    // Without a grade: the topics every phone shared before there were grades.
    for (final topic in [
      joined == null ? 'new_content' : PushTopics.newContent(joined),
      joined == null ? 'new_quizzes' : PushTopics.newQuizzes(joined),
    ]) {
      unawaited(_push.unsubscribe(topic));
    }
  }

  /// All at once, so nothing of this runs late and changes the next student's choices.
  void _leaveTopics() {
    _changes++;
    _onServer = null;
    state = const NotificationSettings();
    unawaited(ref.read(sharedPreferencesProvider).remove(_key));
    _leaveGradeTopics();
  }

  Future<void> _save(NotificationSettings s) async {
    state = s;
    await ref
        .read(sharedPreferencesProvider)
        .setString(_key, jsonEncode(s.toJson()));
  }

  /// Counts the changes, so an answer to an older one never replaces a newer one.
  int _changes = 0;

  /// What the server has, while changes are on their way to it.
  NotificationSettings? _onServer;
  Future<void> _sending = Future.value();

  /// Changes one setting. Shown at once; put back if the server says no.
  /// Two quick changes are sent one after the other, so the last one wins.
  Future<bool> update(NotificationSettings next) async {
    final change = ++_changes;
    _onServer ??= state;
    await _save(next);
    _syncTopics();
    final sent = _sending.then((_) => _send(change, next));
    _sending = sent;
    return sent;
  }

  Future<bool> _send(int change, NotificationSettings next) async {
    if (!ref.mounted || _onServer == null) return false; // signed out meanwhile
    try {
      final res = await ref
          .read(dioProvider)
          .put<Map<String, dynamic>>('/notifications', data: next.toJson());
      if (!ref.mounted || _onServer == null) return true;
      final saved = NotificationSettings.fromJson(res.data!);
      // Cleared before the save: a change made during it starts afresh.
      _onServer = change == _changes ? null : saved;
      if (change == _changes) await _save(saved);
      return true;
    } on DioException {
      if (!ref.mounted) return false;
      // A newer change also holds this one, and is sent next.
      if (change != _changes) return true;
      final saved = _onServer!;
      _onServer = null;
      await _save(saved);
      _syncTopics();
      return false;
    }
  }
}

final notificationSettingsProvider =
    NotifierProvider<NotificationSettingsController, NotificationSettings>(
      NotificationSettingsController.new,
    );
