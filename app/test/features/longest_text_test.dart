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

/// The longest text the admin forms accept, per field.
const _limits = {
  'name': 80,
  'title': 120,
  'quiz_title': 120,
  'subject_name': 80,
  'topic': 120,
  'announcement': 200,
  'prompt': 600,
  'explanation': 600,
  'body': 200,
};

String _long(int n) =>
    ('Internationalisation of Mathematics and ' * 20).substring(0, n);

Object? _stretch(Object? v, [String? key]) => switch (v) {
  Map() => {
    for (final e in v.entries) e.key: _stretch(e.value, e.key as String),
  },
  List() when key == 'options' => [for (final _ in v) _long(300)],
  List() => [for (final x in v) _stretch(x)],
  _ when _limits.containsKey(key) => _long(_limits[key]!),
  _ => v,
};

void main() {
  final l = AppLocalizationsEn();
  late PremiumSigner signer;
  setUpAll(() async => signer = await PremiumSigner.create());

  for (final (size, text) in const [
    (Size(320, 568), 1.0),
    (Size(360, 740), 1.5),
  ]) {
    for (final path in [
      '/home',
      '/progress',
      '/downloads',
      '/profile',
      '/subject/1',
      '/study-plan',
      '/quiz/1',
      '/notifications',
    ]) {
      // Any overflow makes the test fail by itself.
      testWidgets(
        '$path holds the longest names (${size.width.toInt()} wide, text x$text)',
        (t) async {
          final status = await signer.sign();
          final api = FakeApi();
          for (final (p, json) in [
            ('/config', {...configWithExamJson, 'announcement': 'x'}),
            ('/catalog', fiveGradesJson),
            ('/progress', progressJson),
            ('/subjects/1', subjectJson),
            ('/study-plan', planJson()),
            ('/notifications', notificationsJson),
            ('/notifications/history', notificationHistoryJson),
            ('/quizzes/1', quizJson),
          ]) {
            api.on('GET', p, (_) => (200, _stretch(json)));
          }
          api.on('GET', '/premium', (_) => (200, status));
          api.on('POST', '/quiz-attempts', (_) => (201, null));
          final (_, c) = await pumpApp(
            t,
            prefs: {
              ...signedInPrefs,
              'auth_user':
                  '{"id":1,"name":"${_long(120)}","email":"${'a' * 60}@example.com"}',
            },
            api: api,
            screen: size,
            textScale: text,
            overrides: [
              premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
            ],
          );
          final router = c.read(routerProvider);
          const ['/home', '/progress', '/downloads', '/profile'].contains(path)
              ? router.go(path)
              : unawaited(router.push(path));
          await settle(t);
          Future<void> scroll() async {
            for (var i = 0; i < 6; i++) {
              final list = find.byType(Scrollable).hitTestable();
              if (list.evaluate().isEmpty) return;
              await t.drag(
                list.first,
                const Offset(0, -400),
                warnIfMissed: false,
              );
              await t.pump(const Duration(milliseconds: 300));
            }
          }

          await scroll();
          if (path == '/subject/1') {
            for (final tab in [
              l.tabTopics,
              l.tabMistakes,
              l.tabSaved,
              l.tabTextbooks,
            ]) {
              await t.scrollUntilVisible(
                find.text(tab),
                -300,
                scrollable: find.byType(Scrollable).first,
              );
              // The tabs scroll sideways on a small phone.
              await t.ensureVisible(find.text(tab));
              await t.pump();
              await t.tap(find.text(tab), warnIfMissed: false);
              await settle(t);
              await scroll();
            }
          }
          if (path == '/quiz/1') {
            await t.tap(find.text(l.startQuiz));
            await settle(t);
            // Two questions: the answers are under a very long question.
            for (final go in [l.nextQuestion, l.finish]) {
              for (
                var i = 0;
                i < 60 && find.text('A').hitTestable().evaluate().isEmpty;
                i++
              ) {
                await t.drag(find.byType(ListView).last, const Offset(0, -100));
                await t.pump(const Duration(milliseconds: 100));
              }
              await t.tap(find.text('A'));
              await settle(t, rounds: 2);
              await scroll();
              await t.tap(find.text(go));
              await settle(t);
            }
            expect(find.text(l.seeAnswers), findsOneWidget);
            await scroll();
          }
        },
      );
    }
  }
}
