import 'dart:async';
import 'dart:convert';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/auth/auth_controller.dart';
import 'package:dugsisare/features/notifications/push_service.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/premium_signer.dart';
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
    expect(find.text(l.couldNotLoad), findsOneWidget);
    await t.tap(find.byIcon(Icons.chevron_left));
    await settle(t);
    expect(find.text(l.couldNotLoad), findsNothing);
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

  group('"Try again" on the result page', () {
    Future<void> finish(WidgetTester t) async {
      await t.tap(find.text(l.startQuiz));
      await settle(t);
      await t.tap(find.text('4'));
      await settle(t);
      await t.tap(find.text(l.nextQuestion));
      await settle(t);
      await t.tap(find.text('9'));
      await settle(t);
      await t.tap(find.text(l.finish));
      await settle(t);
      expect(find.text(l.tryAgain), findsOneWidget);
    }

    testWidgets('Premium ended meanwhile: asks for Premium', (t) async {
      final signer = await t.runAsync(PremiumSigner.create);
      final on = await t.runAsync(() => signer!.sign());
      final off = await t.runAsync(
        () => signer!.sign(active: false, until: null),
      );
      final api = FakeApi()
        ..on('GET', '/catalog', (_) => (200, catalogJson))
        ..on('GET', '/premium', (_) => (200, on))
        ..on('GET', '/quizzes/2', (_) => (200, premiumQuizJson));
      final (_, c) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api,
        location: '/quiz/2',
        overrides: [
          premiumPublicKeyProvider.overrideWithValue(signer!.publicKeyB64),
        ],
      );
      await finish(t);
      api.on('GET', '/premium', (_) => (200, off));
      await t.runAsync(c.read(premiumControllerProvider.notifier).refresh);
      await settle(t);
      await t.tap(find.text(l.tryAgain));
      await settle(t);
      expect(find.text(l.quizPremiumRequired), findsOneWidget);
      expect(find.text('2 + 2?'), findsNothing);
    });

    testWidgets('signed out meanwhile: asks to sign in', (t) async {
      final api = FakeApi()
        ..on('GET', '/catalog', (_) => (200, catalogJson))
        ..on('GET', '/quizzes/1', (_) => (200, quizJson));
      final (_, c) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api,
        location: '/quiz/1',
      );
      await finish(t);
      await c.read(authControllerProvider.notifier).forceSignedOut();
      await settle(t);
      await t.tap(find.text(l.tryAgain));
      await settle(t);
      expect(find.text(l.signInToQuiz), findsOneWidget);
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
