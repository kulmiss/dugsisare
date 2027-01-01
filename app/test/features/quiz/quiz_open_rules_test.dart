import 'dart:async';
import 'dart:convert';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/notifications/push_service.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();

final premiumQuizJson = {...quizJson}
  ..['id'] = 2
  ..['is_premium'] = true;

/// A tapped "New quiz" notification opens /quiz/:id directly, without the
/// sign-in and Premium checks the subject screen does first.
void main() {
  testWidgets(
    'free student: a Premium quiz asks for Premium, not "could not load"',
    (t) async {
      final api = FakeApi()
        ..on('GET', '/catalog', (_) => (200, catalogJson))
        ..on(
          'GET',
          '/quizzes/2',
          (_) => (
            402,
            {'code': 'premium_required', 'message': 'For Premium members.'},
          ),
        );
      await pumpApp(t, prefs: signedInPrefs, api: api, location: '/quiz/2');
      expect(find.text(l.couldNotLoad), findsNothing);
      expect(find.text(l.quizPremiumRequired), findsOneWidget);
      expect(find.widgetWithText(FilledButton, l.premiumTitle), findsOneWidget);
    },
  );

  testWidgets('Premium ended, offline: a saved Premium quiz stays locked', (
    t,
  ) async {
    final prefs = {
      ...signedInPrefs,
      'cache:/quizzes/2': jsonEncode(premiumQuizJson),
    };
    await pumpApp(
      t,
      prefs: prefs,
      api: FakeApi()..on('GET', '/catalog', (_) => (200, catalogJson)),
      location: '/quiz/2',
    );
    expect(find.text(l.startQuiz), findsNothing);
    expect(find.text(l.quizPremiumRequired), findsOneWidget);
  });

  testWidgets('signed out: the quiz asks to sign in', (t) async {
    final api = FakeApi()
      ..on('GET', '/catalog', (_) => (200, catalogJson))
      ..on('GET', '/quizzes/1', (_) => (401, {'message': 'Unauthenticated.'}));
    await pumpApp(
      t,
      prefs: const {'onboarding_done': true},
      api: api,
      location: '/quiz/1',
    );
    expect(find.text(l.couldNotLoad), findsNothing);
    expect(find.text(l.signInToQuiz), findsOneWidget);
  });

  testWidgets('a saved quiz opens when the server is only too busy', (t) async {
    final api = FakeApi()
      ..on('GET', '/catalog', (_) => (200, catalogJson))
      ..on(
        'GET',
        '/quizzes/1',
        (_) => (429, {'message': 'Too Many Attempts.'}),
      );
    await pumpApp(
      t,
      prefs: {...signedInPrefs, 'cache:/quizzes/1': jsonEncode(quizJson)},
      api: api,
      location: '/quiz/1',
    );
    expect(find.text(l.couldNotLoad), findsNothing);
    expect(find.text(l.startQuiz), findsOneWidget);
  });

  testWidgets('a quiz that cannot load has a way back on the page', (t) async {
    final api = FakeApi()..on('GET', '/catalog', (_) => (200, catalogJson));
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api,
      location: '/home',
    );
    unawaited(c.read(routerProvider).push('/quiz/1'));
    await settle(t);
    expect(find.text(l.noInternetTitle), findsOneWidget);
    await t.tap(find.byIcon(Icons.chevron_left));
    await settle(t);
    expect(find.text(l.noInternetTitle), findsNothing);
  });

  testWidgets('a free quiz still opens normally', (t) async {
    final api = FakeApi()
      ..on('GET', '/catalog', (_) => (200, catalogJson))
      ..on('GET', '/quizzes/1', (_) => (200, quizJson));
    await pumpApp(t, prefs: signedInPrefs, api: api, location: '/quiz/1');
    expect(find.text(l.startQuiz), findsOneWidget);
  });

  group('a notification tapped during a quiz', () {
    Future<_TapPush> tapReminder(WidgetTester t) async {
      final push = _TapPush();
      addTearDown(push.taps.close);
      final api = FakeApi()
        ..on('GET', '/catalog', (_) => (200, catalogJson))
        ..on('GET', '/progress', (_) => (200, progressJson))
        ..on('GET', '/quizzes/1', (_) => (200, quizJson));
      await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api,
        push: push,
        location: '/quiz/1',
      );
      // Practice is kept on the phone. Only Exam mode can be lost.
      await t.tap(find.text(l.modeExam));
      await t.pump();
      await t.tap(find.text(l.startQuiz));
      await settle(t);
      push.remind();
      await settle(t);
      return push;
    }

    testWidgets('asks before the quiz is lost', (t) async {
      await tapReminder(t);
      expect(find.text(l.quitQuizTitle), findsOneWidget);
      await t.tap(find.text(l.stay));
      await settle(t);
      expect(find.text('2 + 2?'), findsOneWidget);
    });

    testWidgets('a second tap does not get past the question', (t) async {
      final push = await tapReminder(t);
      push.remind();
      await settle(t);
      expect(find.text(l.quitQuizTitle), findsOneWidget);
      await t.tap(find.text(l.stay));
      await settle(t);
      expect(find.text('2 + 2?'), findsOneWidget);
    });
  });
}

class _TapPush extends NoPushService {
  final taps = StreamController<PushMessage>.broadcast();
  void remind() => taps.add(
    const PushMessage(
      id: 'r',
      title: 'Time to study',
      body: '',
      data: {'type': 'daily_reminder'},
    ),
  );
  @override
  Future<bool> start() async => true;
  @override
  Stream<PushMessage> get onOpened => taps.stream;
}
