import 'dart:async';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/premium_signer.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

/// Cheap small phones, phones held sideways, and phones set to larger text.
const _phones = [
  (size: Size(320, 568), text: 1.0),
  (size: Size(360, 640), text: 1.5),
  (size: Size(640, 360), text: 1.0), // held sideways
  (size: Size(320, 568), text: 2.0),
  if (bool.fromEnvironment('ALL_SIZES')) ...[
    (size: Size(360, 640), text: 1.0),
    (size: Size(360, 740), text: 2.0),
  ],
];

const _tabs = ['/home', '/progress', '/downloads', '/profile'];

const _longQuiz = {
  'id': 1,
  'subject_id': 1,
  'title': 'Mechanics and motion in a straight line',
  'is_premium': false,
  'time_limit_minutes': 120,
  'questions': [
    {
      'id': 1,
      'prompt':
          'A car of mass 1200 kg starts from rest and moves along a straight, '
          'level road. The engine gives a constant driving force of 3000 N '
          'while friction and air resistance together give a constant force '
          'of 600 N against the motion. The driver keeps this up for 10 '
          'seconds, then switches the engine off and lets the car roll to a '
          'stop. How far does the car travel in total, to the nearest metre?',
      'options': ['100 m', '300 m', '500 m', '700 m'],
      'correct_index': 2,
      'explanation': 'Because.',
    },
  ],
};

void main() {
  final l = AppLocalizationsEn();
  late PremiumSigner signer;
  setUpAll(() async => signer = await PremiumSigner.create());

  for (final phone in _phones) {
    final name =
        '${phone.size.width.toInt()}x${phone.size.height.toInt()}, '
        'text x${phone.text}';

    // Any overflow makes the test fail by itself.
    Future<void> open(
      WidgetTester t,
      String? path, {
      bool signedIn = true,
      bool premium = true,
      String minVersion = '1.0.0',
    }) async {
      final status = premium
          ? await signer.sign()
          : await signer.sign(active: false, until: null);
      final api = FakeApi()
        ..on(
          'GET',
          '/config',
          (_) => (200, {...configWithExamJson, 'min_app_version': minVersion}),
        )
        ..on('GET', '/catalog', (_) => (200, fiveGradesJson))
        ..on('GET', '/progress', (_) => (200, progressJson))
        ..on('GET', '/subjects/1', (_) => (200, subjectJson))
        ..on('GET', '/study-plan', (_) => (200, planJson()))
        ..on(
          'GET',
          '/payments',
          (_) => (
            200,
            {
              'payments': [payment()],
            },
          ),
        )
        ..on(
          'POST',
          '/payments',
          (_) => (
            402,
            {
              'message': l.payNotCompleted,
              'payment': payment(status: 'expired'),
            },
          ),
        )
        ..on('GET', '/premium', (_) => (200, status))
        ..on('GET', '/quizzes/1', (_) => (200, _longQuiz));
      final (_, c) = await pumpApp(
        t,
        prefs: path == null
            ? const {}
            : signedIn
            ? signedInPrefs
            : const {'onboarding_done': true},
        api: api,
        screen: phone.size,
        textScale: phone.text,
        overrides: [
          premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
        ],
      );
      if (path == null) return;
      final router = c.read(routerProvider);
      _tabs.contains(path) ? router.go(path) : unawaited(router.push(path));
      await settle(t);
      final list = find.byType(Scrollable);
      for (var i = 0; i < 3 && list.evaluate().isNotEmpty; i++) {
        await t.drag(list.first, const Offset(0, -400), warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 300));
      }
    }

    for (final path in [
      ..._tabs,
      '/subject/1',
      '/premium',
      '/study-plan',
      '/payments',
      '/notifications/settings',
      '/help',
      '/account',
    ]) {
      testWidgets('$path fits ($name)', (t) => open(t, path));
    }

    testWidgets(
      '/progress without Premium fits ($name)',
      (t) => open(t, '/progress', premium: false),
    );

    for (final path in ['/sign-in', '/profile', '/quiz/1']) {
      testWidgets(
        '$path signed out fits ($name)',
        (t) => open(t, path, signedIn: false),
      );
    }

    testWidgets('welcome fits ($name)', (t) async {
      await open(t, null);
      await t.tap(find.text(l.skip));
      await settle(t);
      expect(find.text(l.gradeQuestion), findsOneWidget);
      final grade = find.byKey(const Key('welcome-grade-1'));
      await scrollListTo(t, 'welcome-grades', grade);
      await t.tap(grade);
      await settle(t);
      await t.tap(find.text(l.next));
      await settle(t);
      expect(find.text(l.regionQuestion), findsOneWidget);
    });

    testWidgets('"please update" fits ($name)', (t) async {
      await open(t, '/home', minVersion: '9.0.0');
      expect(find.text(l.updateTitle), findsOneWidget);
    });

    testWidgets('payment not completed fits ($name)', (t) async {
      await open(t, '/premium', premium: false);
      final pay = find.text(l.payWith(r'$8'));
      await t.scrollUntilVisible(pay, 80);
      await t.tap(pay);
      await settle(t, rounds: 2);
      // The keyboard covers the lower part of the screen while typing.
      t.view.viewInsets = FakeViewPadding(
        bottom: t.view.physicalSize.height * 0.4,
      );
      await t.enterText(find.byKey(const Key('wallet-number')), '612345678');
      await settle(t, rounds: 2);
      final send = find.byKey(const Key('wallet-pay'));
      expect(send.hitTestable(), findsOneWidget);
      await t.tap(send);
      t.view.resetViewInsets();
      await settle(t);
      await t.ensureVisible(find.text(l.payNotCompleted));
      await t.pump();
      expect(find.text(l.payNotCompleted).hitTestable(), findsOneWidget);
    });

    testWidgets('a long question can be answered to the end ($name)', (
      t,
    ) async {
      await open(t, '/quiz/1');
      await t.tap(find.text(l.startQuiz));
      await settle(t, rounds: 2);
      final option = find.text('500 m');
      await t.scrollUntilVisible(
        option,
        80,
        scrollable: find.byType(Scrollable).last,
      );
      await t.pump();
      await t.tap(option);
      await t.pump();
      await t.tap(find.text(l.finish));
      await settle(t);
      expect(find.text(l.seeAnswers), findsOneWidget);
    });
  }
}
