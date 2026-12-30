import 'dart:async';
import 'dart:convert';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/core/storage/prefs.dart';
import 'package:dugsisare/features/auth/auth_controller.dart';
import 'package:dugsisare/features/notifications/notification_settings.dart';
import 'package:dugsisare/features/notifications/push_bridge.dart';
import 'package:dugsisare/features/notifications/push_service.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/features/progress/progress_models.dart';
import 'package:dugsisare/features/progress/progress_repository.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/premium_signer.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();

FakeApi api() => FakeApi()
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  ..on('GET', '/config', (_) => (200, configWithExamJson))
  ..on('GET', '/progress', (_) => (200, progressJson))
  ..on('GET', '/notifications', (_) => (200, notificationsJson))
  ..on('GET', '/subjects/1', (_) => (200, subjectJson))
  ..on('GET', '/quizzes/1', (_) => (200, quizJson));

class RecordingPush extends NoPushService {
  final subscribed = <String>{};
  @override
  Future<bool> start() async => true;
  @override
  Future<String?> token() async => 'fcm-token-1';
  @override
  Future<void> subscribe(String topic) async => subscribed.add(topic);
  @override
  Future<void> unsubscribe(String topic) async => subscribed.remove(topic);
}

/// Firebase keeps a topic change waiting, with no answer, until the phone reaches its servers.
class _WaitingPush extends RecordingPush {
  final waiting = <Completer<void>>[];
  Future<void> _wait() {
    final c = Completer<void>();
    waiting.add(c);
    return c.future;
  }

  @override
  Future<void> subscribe(String topic) async {
    await _wait();
    await super.subscribe(topic);
  }

  @override
  Future<void> unsubscribe(String topic) async {
    await _wait();
    await super.unsubscribe(topic);
  }

  void backOnline() {
    for (final c in [...waiting]) {
      if (!c.isCompleted) c.complete();
    }
  }
}

void main() {
  group('models', () {
    test('progress parses and finds weak topics', () {
      final p = ProgressSummary.fromJson(progressJson);
      expect(p.streak.current, 3);
      expect(p.streak.badges.where((b) => b.earned).map((b) => b.weeks), [4]);
      expect(p.history.last.percent, 70);
      expect(p.subjects.first.weakTopics.single.topic, 'Quadratic equations');
      expect(p.exam.daysLeft, 157);
    });

    test('missing fields fall back safely', () {
      final p = ProgressSummary.fromJson(const {});
      expect(p.quizzesDone, 0);
      expect(p.averagePercent, isNull);
      expect(p.streak.current, 0);
      expect(p.streak.badges, hasLength(3));
      expect(p.exam.showOn(DateTime(2026)), isFalse);
    });

    test('study plan fraction is capped', () {
      final plan = StudyPlan.fromJson(planJson(goal: 10));
      expect(plan.todayFraction, 1.0);
      expect(StudyPlan.fromJson(planJson()).todayFraction, closeTo(0.33, 0.01));
    });

    test('reminder time is shown in 12-hour time', () {
      expect(formatReminderTime('19:00'), '7:00 PM');
      expect(formatReminderTime('00:05'), '12:05 AM');
      expect(formatReminderTime('12:30'), '12:30 PM');
    });

    test('tapped notifications open the right screen', () {
      expect(pushRoute({'type': 'streak'}), '/progress');
      expect(pushRoute({'type': 'daily_reminder'}), '/progress');
      expect(pushRoute({'type': 'new_quizzes', 'quiz_id': '7'}), '/quiz/7');
      expect(
        pushRoute({'type': 'new_content', 'subject_id': '3'}),
        '/subject/3',
      );
      expect(pushRoute({'type': 'announcements'}), isNull);
    });
  });

  group('progress tab', () {
    testWidgets('shows streak, countdown, scores and weak topics', (t) async {
      await pumpApp(t, prefs: signedInPrefs, api: api(), location: '/progress');
      expect(find.text(l.streakWeeks(3)), findsOneWidget);
      expect(find.text(l.examCountdownDays(157)), findsOneWidget);
      expect(find.byKey(const Key('study-plan-locked')), findsOneWidget);
      await scrollToCenter(t, find.text('Mathematics'));
      expect(find.text(l.weakTopics('Quadratic equations')), findsOneWidget);
      expect(find.text(l.noWeakTopics), findsOneWidget);
    });

    testWidgets('signed out: countdown is free, progress needs sign-in', (
      t,
    ) async {
      await pumpApp(
        t,
        prefs: const {'onboarding_done': true},
        api: api(),
        location: '/progress',
      );
      expect(find.text(l.examCountdownDays(157)), findsOneWidget);
      expect(find.text(l.progressSignIn), findsOneWidget);
    });

    testWidgets('offline: shows the saved copy', (t) async {
      final prefs = {
        ...signedInPrefs,
        'progress:1:1': jsonEncode(progressJson),
      };
      await pumpApp(
        t,
        prefs: prefs,
        api: FakeApi()..on('GET', '/catalog', (_) => (200, catalogJson)),
        location: '/progress',
      );
      expect(find.text(l.streakWeeks(3)), findsOneWidget);
    });

    testWidgets('no quizzes yet shows a calm empty state', (t) async {
      final fake = api()
        ..on('GET', '/progress', (_) => (200, {'quizzes_done': 0}));
      await pumpApp(t, prefs: signedInPrefs, api: fake, location: '/progress');
      expect(find.text(l.progressEmptyTitle), findsOneWidget);
      expect(find.text(l.streakWeeks(0)), findsOneWidget);
      expect(find.text(l.streakStart), findsOneWidget);
    });
  });

  test('the countdown follows the phone clock, not the day it was fetched', () {
    final e = ExamCountdown.fromJson(const {
      'date': '2027-05-20',
      'days_left': 157,
    });
    expect(e.daysLeftOn(DateTime(2026, 12, 14, 9)), 157);
    expect(e.daysLeftOn(DateTime(2026, 12, 24, 23, 30)), 147);
    expect(e.daysLeftOn(DateTime(2027, 5, 20, 8)), 0);
    expect(e.daysLeftOn(DateTime(2027, 6, 1)), 0);
    expect(const ExamCountdown().daysLeftOn(DateTime(2027)), isNull);
  });

  testWidgets('offline for days: the saved countdown still counts down', (
    t,
  ) async {
    final prefs = {
      ...signedInPrefs,
      'cache:/config': jsonEncode(configWithExamJson),
      'progress:1:1': jsonEncode(progressJson),
    };
    await pumpApp(
      t,
      prefs: prefs,
      api: FakeApi()..on('GET', '/catalog', (_) => (200, catalogJson)),
      location: '/progress',
      now: fixedNow.add(const Duration(days: 10)),
    );
    expect(find.text(l.examCountdownDays(147)), findsOneWidget);
    expect(find.text(l.examCountdownDays(157)), findsNothing);
  });

  testWidgets('home shows the streak badge and the exam countdown', (t) async {
    await pumpApp(t, prefs: signedInPrefs, api: api(), location: '/home');
    expect(find.byKey(const Key('streak-chip')), findsOneWidget);
    expect(find.text(l.streakShort(3)), findsOneWidget);
    expect(find.byKey(const Key('exam-countdown')), findsOneWidget);
  });

  testWidgets('a finished quiz is saved, and kept for later when offline', (
    t,
  ) async {
    var online = false;
    final posted = <Map<String, dynamic>>[];
    final fake = api()
      ..on('POST', '/attempts', (o) {
        if (!online) return (503, {'code': 'down'});
        posted.add((o.data as Map).cast<String, dynamic>());
        return (201, {'attempt': {}, 'streak': {}});
      });
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: fake,
      location: '/home',
    );
    final repo = c.read(progressRepositoryProvider);
    c.read(routerProvider).push('/quiz/1', extra: 'Mathematics');
    await settle(t);
    await t.tap(find.text(l.startQuiz));
    await settle(t);
    await t.tap(find.text('4'));
    await settle(t);
    await t.tap(find.text(l.nextQuestion));
    await settle(t);
    await t.tap(find.text('6'));
    await settle(t);
    await t.tap(find.text(l.finish));
    await settle(t);
    expect(find.text('50%'), findsOneWidget);

    expect(repo.pending(), hasLength(1));
    final saved = repo.pending().single;
    expect(saved['quiz_id'], 1);
    expect(saved['mode'], 'practice');
    expect(saved['answers'], [
      {'question_id': 101, 'chosen': 1},
      {'question_id': 102, 'chosen': 0},
    ]);

    online = true;
    await t.runAsync(repo.flush);
    expect(posted.single['client_id'], saved['client_id']);
    expect(repo.pending(), isEmpty);
  });

  testWidgets('a refused attempt is dropped so the queue never gets stuck', (
    t,
  ) async {
    final fake = api()
      ..on('POST', '/attempts', (_) => (404, {'code': 'quiz_not_found'}));
    final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: fake);
    final repo = c.read(progressRepositoryProvider);
    await c.read(sharedPreferencesProvider).setStringList(
      'pending_attempts:1',
      [
        jsonEncode({
          'client_id': 'a',
          'quiz_id': 9,
          'mode': 'exam',
          'answers': [],
        }),
      ],
    );
    await t.runAsync(repo.flush);
    expect(repo.pending(), isEmpty);
  });

  // Not our server's words about this quiz: a page of the web host or of a Wi-Fi sign-in,
  // or an account that is blocked for now. Deleting the quiz would lose it for good.
  for (final (name, answer) in <(String, (int, Object?))>[
    ('a web page with 403', (403, '<html>Forbidden</html>')),
    ('a web page with 404', (404, '<html>Not found</html>')),
    ('a blocked account', (403, {'code': 'banned'})),
  ]) {
    testWidgets('$name does not delete a finished quiz', (t) async {
      final fake = api()..on('POST', '/attempts', (_) => answer);
      final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: fake);
      final repo = c.read(progressRepositoryProvider);
      await c.read(sharedPreferencesProvider).setStringList(
        'pending_attempts:1',
        [
          jsonEncode({
            'client_id': 'a',
            'quiz_id': 9,
            'mode': 'exam',
            'answers': [],
          }),
        ],
      );
      await t.runAsync(repo.flush);
      expect(repo.pending(), hasLength(1));
    });
  }

  group('study plan', () {
    late PremiumSigner signer;
    setUpAll(() async => signer = await PremiumSigner.create());

    Future<FakeApi> openPlan(WidgetTester t) async {
      final fake = api()
        ..on('GET', '/study-plan', (_) => (200, planJson()))
        ..on('PUT', '/study-plan', (o) {
          final g = (o.data as Map)['daily_goal'] as int?;
          return (200, planJson(goal: g ?? 10, custom: g != null));
        });
      await pumpApp(
        t,
        prefs: {
          ...signedInPrefs,
          'premium_status': jsonEncode(await signer.sign()),
        },
        api: fake,
        location: '/progress',
        overrides: [
          premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
        ],
      );
      return fake;
    }

    testWidgets('premium students open the plan and change the goal', (
      t,
    ) async {
      final fake = await openPlan(t);
      expect(find.text(l.studyPlanToday(10, 30)), findsOneWidget);
      await t.tap(find.byKey(const Key('study-plan-card')));
      await settle(t);
      expect(find.text('Quadratic equations'), findsOneWidget);
      await t.tap(find.byKey(const Key('goal-40')));
      await settle(t);
      final put = fake.requests.where((r) => r.method == 'PUT').single;
      expect(put.data, {'daily_goal': 40});
      expect(find.text(l.studyPlanToday(10, 40)), findsOneWidget);
    });

    testWidgets('picking the suggested goal follows the suggestion', (t) async {
      final fake = await openPlan(t);
      await t.tap(find.byKey(const Key('study-plan-card')));
      await settle(t);
      await t.tap(find.byKey(const Key('goal-10')));
      await settle(t);
      expect(fake.requests.where((r) => r.method == 'PUT').single.data, {
        'daily_goal': null,
      });
    });
  });

  group('notifications', () {
    testWidgets('signing in sends the push token and joins topics', (t) async {
      final push = RecordingPush();
      final fake = api()..on('PUT', '/push-token', (_) => (204, null));
      await pumpApp(t, prefs: signedInPrefs, api: fake, push: push);
      final put = fake.requests.where((r) => r.path == '/push-token').single;
      expect(put.data, {'token': 'fcm-token-1'});
      expect(push.subscribed, {
        'announcements',
        'new_content_grade_1',
        'new_quizzes_grade_1',
      });
    });

    testWidgets('turning a type off saves it and leaves the topic', (t) async {
      final push = RecordingPush();
      final fake = api()
        ..on('PUT', '/push-token', (_) => (204, null))
        ..on('PUT', '/notifications', (o) => (200, o.data));
      final (_, c) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: fake,
        location: '/profile',
        push: push,
      );
      await scrollToCenter(t, find.byKey(const Key('notify-quizzes')));
      await t.tap(find.byKey(const Key('notify-quizzes')));
      await settle(t);
      final put = fake.requests
          .where((r) => r.method == 'PUT' && r.path == '/notifications')
          .single;
      expect((put.data as Map)['new_quizzes'], false);
      expect(push.subscribed, isNot(contains('new_quizzes')));
      expect(c.read(notificationSettingsProvider).newQuizzes, isFalse);
    });

    testWidgets('a failed save puts the switch back', (t) async {
      final fake = api()
        ..on('PUT', '/notifications', (_) => (500, {'code': 'x'}));
      final (_, c) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: fake,
        location: '/profile',
      );
      await scrollToCenter(t, find.byKey(const Key('notify-streak')));
      await t.tap(find.byKey(const Key('notify-streak')));
      await settle(t);
      expect(c.read(notificationSettingsProvider).streak, isTrue);
      expect(find.text(l.goalSaveFailed), findsOneWidget);
    });

    group('two switches tapped quickly on a slow connection', () {
      /// Turns off quizzes, then streaks, before the first answer is there.
      Future<(ProviderContainer, List<Object?>)> twoTaps(
        WidgetTester t,
        List<int> answers,
      ) async {
        final fake = api();
        final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: fake);
        final first = Completer<void>();
        final saved = <Object?>[];
        var n = 0;
        fake
          ..hold = ((o) =>
              o.method == 'PUT' && (o.data as Map)['streak'] == true
              ? first.future
              : null)
          ..on('PUT', '/notifications', (o) {
            final status = answers[n++];
            if (status == 200) saved.add(o.data);
            return (status, status == 200 ? o.data : {'code': 'x'});
          });
        NotificationSettings now() => c.read(notificationSettingsProvider);
        final ctrl = c.read(notificationSettingsProvider.notifier);
        ctrl.update(now().copyWith(newQuizzes: false)).ignore();
        await settle(t);
        ctrl.update(now().copyWith(streak: false)).ignore();
        await settle(t);
        first.complete();
        await settle(t);
        return (c, saved);
      }

      testWidgets('both stay off, on the server too', (t) async {
        final (c, saved) = await twoTaps(t, [200, 200]);
        final s = c.read(notificationSettingsProvider);
        expect((s.newQuizzes, s.streak), (false, false));
        expect((saved.last as Map)['new_quizzes'], false);
        expect((saved.last as Map)['streak'], false);
      });

      testWidgets('the first save failing does not undo the second', (t) async {
        final (c, saved) = await twoTaps(t, [500, 200]);
        final s = c.read(notificationSettingsProvider);
        expect(s.toJson(), saved.last);
        expect(s.streak, isFalse);
      });

      testWidgets('both failing puts both back', (t) async {
        final (c, _) = await twoTaps(t, [500, 500]);
        final s = c.read(notificationSettingsProvider);
        expect((s.newQuizzes, s.streak), (true, true));
      });
    });

    testWidgets('Firebase not answering does not hold back the save', (
      t,
    ) async {
      final fake = api()
        ..on('PUT', '/push-token', (_) => (204, null))
        ..on('PUT', '/notifications', (o) => (200, o.data));
      final (_, c) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: fake,
        push: _WaitingPush(),
      );
      final n = c.read(notificationSettingsProvider.notifier);
      var done = false;
      n
          .update(
            c.read(notificationSettingsProvider).copyWith(dailyReminder: false),
          )
          .then((_) => done = true);
      await settle(t);
      final puts = fake.requests.where(
        (r) => r.method == 'PUT' && r.path == '/notifications',
      );
      expect(puts, hasLength(1), reason: 'the server sends the reminders');
      expect((puts.first.data as Map)['daily_reminder'], false);
      expect(done, isTrue);
    });

    testWidgets('a late answer to a sign-out leaves the next student alone', (
      t,
    ) async {
      final push = _WaitingPush();
      final fake = api()
        ..on('PUT', '/push-token', (_) => (204, null))
        ..on(
          'GET',
          '/notifications',
          (_) => (200, {...notificationsJson, 'reminder_time': '06:30'}),
        )
        ..on(
          'POST',
          '/auth/google',
          (_) => (
            200,
            {
              'token': 'x',
              'user': {'id': 2, 'name': 'B C', 'email': 'b@example.com'},
            },
          ),
        );
      final (_, c) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: fake,
        push: push,
      );
      final auth = c.read(authControllerProvider.notifier);
      await t.runAsync(auth.signOut);
      await settle(t);
      expect(c.read(notificationSettingsProvider).reminderTime, '19:00');
      await t.runAsync(auth.signInWithGoogle);
      await settle(t);
      for (var i = 0; i < 12; i++) {
        push.backOnline();
        await settle(t, rounds: 1);
      }
      expect(c.read(notificationSettingsProvider).reminderTime, '06:30');
      expect(push.subscribed, {
        'announcements',
        'new_content_grade_1',
        'new_quizzes_grade_1',
      });
    });

    testWidgets('profile shows streak badges', (t) async {
      await pumpApp(t, prefs: signedInPrefs, api: api(), location: '/profile');
      final semantics = t.ensureSemantics();
      await scrollToCenter(t, find.byKey(const Key('badge-4')));
      expect(find.bySemanticsLabel(l.badgeEarned(4)), findsOneWidget);
      expect(find.bySemanticsLabel(l.badgeLocked(8)), findsOneWidget);
      expect(find.bySemanticsLabel(l.badgeLocked(12)), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('signing out clears saved choices', (t) async {
      final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: api());
      await t.runAsync(c.read(authControllerProvider.notifier).signOut);
      await settle(t);
      expect(c.read(notificationSettingsProvider).newQuizzes, isTrue);
    });
  });

  testWidgets('tapping Finish twice counts the quiz once', (t) async {
    final fake = api()
      ..on('POST', '/attempts', (_) => (201, {'attempt': {}, 'streak': {}}));
    final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: fake);
    c.read(routerProvider).push('/quiz/1', extra: 'Mathematics');
    await settle(t);
    await t.tap(find.text(l.startQuiz));
    await settle(t);
    await t.tap(find.text('4'));
    await settle(t);
    await t.tap(find.text(l.nextQuestion));
    await settle(t);
    await t.tap(find.text('9'));
    await t.pump();
    await t.tap(find.text(l.finish));
    await t.tap(find.text(l.finish), warnIfMissed: false);
    await settle(t);
    expect(fake.requests.where((r) => r.path == '/attempts'), hasLength(1));
    expect(find.text('100%'), findsOneWidget);
  });

  testWidgets('signing out removes saved progress from the phone', (t) async {
    final (_, c) = await pumpApp(
      t,
      prefs: {...signedInPrefs, 'progress:1:1': jsonEncode(progressJson)},
      api: api(),
    );
    await t.runAsync(c.read(authControllerProvider.notifier).signOut);
    await settle(t);
    expect(c.read(sharedPreferencesProvider).getString('progress:1:1'), isNull);
  });
}
