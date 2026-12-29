import 'dart:convert';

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

  testWidgets('a free quiz still opens normally', (t) async {
    final api = FakeApi()
      ..on('GET', '/catalog', (_) => (200, catalogJson))
      ..on('GET', '/quizzes/1', (_) => (200, quizJson));
    await pumpApp(t, prefs: signedInPrefs, api: api, location: '/quiz/1');
    expect(find.text(l.startQuiz), findsOneWidget);
  });
}
