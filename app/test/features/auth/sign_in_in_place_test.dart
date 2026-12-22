import 'dart:convert';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/auth/sign_in_screen.dart';
import 'package:dugsisare/features/quiz/quiz_screens.dart';
import 'package:dugsisare/features/reader/reader_screen.dart';
import 'package:dugsisare/core/content/models.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();

FakeApi api() => FakeApi()
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  // Purchases off, so the Premium offer does not cover the page under test.
  ..on(
    'GET',
    '/config',
    (_) => (
      200,
      {
        ...configJson,
        'features': {'premium_purchase': false},
      },
    ),
  )
  ..on('GET', '/quizzes/1', (_) => (200, quizJson))
  ..on(
    'POST',
    '/auth/google',
    (_) => (
      200,
      {
        'token': 'x',
        'user': {'id': 1, 'name': 'A B', 'email': 'a@example.com'},
      },
    ),
  );

void main() {
  testWidgets('signing in on a quiz opened from a notification keeps it open', (
    t,
  ) async {
    final (_, c) = await pumpApp(
      t,
      prefs: const {'onboarding_done': true},
      api: api(),
    );
    c.read(routerProvider).push('/quiz/1');
    await settle(t);
    expect(find.text(l.signInToQuiz), findsOneWidget);
    await t.tap(find.text(l.continueWithGoogle));
    await settle(t);
    await settle(t);
    expect(find.byType(QuizFlowScreen), findsOneWidget);
    expect(find.text(l.startQuiz), findsOneWidget);
  });

  testWidgets('signing in on a saved file keeps the reader open', (t) async {
    final saved = {
      ...exam(11, 2024, 1),
      'kind': 'exam',
      'subject_id': 1,
      'subject_name': 'Mathematics',
    };
    final (_, c) = await pumpApp(
      t,
      prefs: {
        'onboarding_done': true,
        'downloads_index': jsonEncode({
          'exam:11': {'item': saved, 'bytes': 10, 'saved_at': '2026-12-01'},
        }),
      },
      api: api(),
    );
    c
        .read(routerProvider)
        .push('/reader', extra: ContentItem.fromStored(saved));
    await settle(t);
    await t.tap(find.text(l.continueWithGoogle));
    await settle(t);
    await settle(t);
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect(find.text(l.signInToOpen), findsNothing);
  });

  testWidgets('the sign-in page itself still closes', (t) async {
    final (_, c) = await pumpApp(
      t,
      prefs: const {'onboarding_done': true},
      api: api(),
    );
    c.read(routerProvider).push('/sign-in');
    await settle(t);
    await t.tap(find.text(l.continueWithGoogle));
    await settle(t);
    await settle(t);
    expect(find.byType(SignInScreen), findsNothing);
  });
}
