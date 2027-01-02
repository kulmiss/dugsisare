import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_api.dart';
import '../helpers/premium_signer.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

/// Words cut in the middle on the screen, like "eveni" + "ng".
List<String> brokenWords(WidgetTester t) {
  final broken = <String>[];
  for (final p in t.allRenderObjects.whereType<RenderParagraph>().toSet().where(
    (p) => p.hasSize && p.attached,
  )) {
    final text = p.text.toPlainText();
    for (final w in RegExp(r'[A-Za-z0-9:.%\$]+').allMatches(text)) {
      final lines = p
          .getBoxesForSelection(
            TextSelection(baseOffset: w.start, extentOffset: w.end),
          )
          .map((b) => b.top.round())
          .toSet();
      if (lines.length > 1) broken.add('"${w[0]}" in "$text"');
    }
  }
  return broken;
}

void main() {
  final l = AppLocalizationsEn();
  late PremiumSigner signer;
  setUpAll(() async => signer = await PremiumSigner.create());

  for (final (size, text) in [
    (const Size(320, 568), 1.3),
    (const Size(360, 640), 2.0),
  ]) {
    for (final path in [
      '/home',
      '/progress',
      '/downloads',
      '/sign-in',
      '/premium',
      '/payments',
      '/study-plan',
      '/profile',
      '/notifications/settings',
      '/help',
      '/account',
      '/notifications',
      '/subject/1',
      '/quiz/1',
    ]) {
      testWidgets('$path breaks no word (${size.width}, text x$text)', (
        t,
      ) async {
        final status = await signer.sign();
        final api = FakeApi()
          ..on('GET', '/premium', (_) => (200, status))
          ..on(
            'GET',
            '/payments',
            (_) => (
              200,
              {
                'payments': [payment(), payment(id: 8, status: 'pending')],
              },
            ),
          )
          ..on('GET', '/study-plan', (_) => (200, planJson()))
          ..on('GET', '/notifications', (_) => (200, notificationsJson))
          ..on(
            'GET',
            '/notifications/history',
            (_) => (200, notificationHistoryJson),
          )
          ..on('GET', '/subjects/1', (_) => (200, subjectJson))
          ..on(
            'GET',
            '/quizzes/1',
            (_) => (200, {...quizJson, 'time_limit_minutes': 180}),
          )
          ..on('GET', '/config', (_) => (200, configWithExamJson))
          ..on('GET', '/catalog', (_) => (200, catalogJson))
          ..on('GET', '/progress', (_) => (200, progressJson));
        final (_, c) = await pumpApp(
          t,
          prefs: {
            ...signedInPrefs,
            'auth_user':
                '{"id":1,"name":"Abdirahman Hassan","email":"a@x.com"}',
          },
          api: api,
          screen: size,
          textScale: text,
          overrides: [
            premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
          ],
        );
        c.read(routerProvider).go(path);
        await settle(t);
        expect(brokenWords(t), isEmpty);
        if (path != '/quiz/1') return;
        await t.tap(find.text(l.startQuiz));
        await settle(t);
        expect(brokenWords(t), isEmpty);
        for (final button in [l.nextQuestion, l.finish]) {
          await t.tap(find.text('A'));
          await settle(t);
          expect(brokenWords(t), isEmpty);
          await t.tap(find.text(button));
          await settle(t);
        }
        expect(find.text(l.seeAnswers), findsOneWidget);
        expect(brokenWords(t), isEmpty);
      });
    }
  }
}
