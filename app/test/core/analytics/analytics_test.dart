import 'package:dugsisare/core/analytics/analytics.dart';
import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_analytics.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();

FakeApi api() => FakeApi()
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  ..on('GET', '/config', (_) => (200, configJson))
  ..on('GET', '/subjects/1', (_) => (200, subjectJson))
  ..on('GET', '/quizzes/1', (_) => (200, quizJson));

void main() {
  test('page names carry no ids', () {
    expect(screenName('/home'), 'home');
    expect(screenName('/subject/:id'), 'subject');
    expect(screenName('/study-plan'), 'study_plan');
    expect(screenName('/payments/:id'), 'payments');
    expect(screenName('/'), 'home');
  });

  testWidgets('each opened page is counted once, also pages on top', (t) async {
    final a = FakeAnalytics();
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(),
      overrides: [analyticsProvider.overrideWithValue(a)],
    );
    expect(a.screens, ['home']);
    final router = c.read(routerProvider);
    router.push('/subject/1');
    await settle(t);
    expect(a.screens, ['home', 'subject']);
    router.pop();
    await settle(t);
    router.go('/profile');
    await settle(t);
    expect(a.screens, ['home', 'subject', 'home', 'profile']);
  });

  testWidgets('a quiz is counted without score or answers', (t) async {
    final a = FakeAnalytics();
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(),
      location: '/quiz/1',
      overrides: [analyticsProvider.overrideWithValue(a)],
    );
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
    expect(a.eventNames, ['quiz_start', 'quiz_finish']);
    for (final (_, details) in a.events) {
      expect(details, {'quiz_id': '1', 'mode': 'practice'});
    }
  });

  testWidgets('leaving a quiz says at which question', (t) async {
    final a = FakeAnalytics();
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(),
      overrides: [analyticsProvider.overrideWithValue(a)],
    );
    c.read(routerProvider).push('/quiz/1');
    await settle(t);
    await t.tap(find.text(l.modeExam));
    await t.pump();
    await t.tap(find.text(l.startQuiz));
    await settle(t);
    await t.binding.handlePopRoute();
    await settle(t);
    await t.tap(find.text(l.leave));
    await t.pump();
    expect(a.events.last.$1, 'quiz_leave');
    expect(a.events.last.$2['question'], 1);
  });

  testWidgets('paying counts the plan, never the wallet number', (t) async {
    final a = FakeAnalytics();
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api()
        ..on(
          'POST',
          '/payments',
          (_) => (402, {'payment': payment(status: 'failed'), 'message': 'no'}),
        ),
      location: '/premium',
      overrides: [analyticsProvider.overrideWithValue(a)],
    );
    await t.enterText(find.byKey(const Key('wallet-number')), '61 234 5678');
    await t.tap(find.text(l.payWith(r'$8')));
    await settle(t);
    expect(a.eventNames, ['premium_pay_start', 'premium_pay_failed']);
    for (final (_, details) in a.events) {
      expect(details, {'plan': 'yearly'});
    }
  });
}
