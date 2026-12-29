import 'dart:async';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/auth/google_auth.dart';
import 'package:dugsisare/features/auth/sign_in_screen.dart';
import 'package:dugsisare/features/subject/subject_screen.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

/// Google answers only when the test says so.
class _SlowGoogle implements GoogleAuth {
  final answer = Completer<String>();
  @override
  Future<String> getIdToken() => answer.future;
  @override
  Future<void> signOut() async {}
}

void main() {
  final l = AppLocalizationsEn();
  FakeApi api() => FakeApi()
    ..on('GET', '/catalog', (_) => (200, catalogJson))
    ..on('GET', '/subjects/1', (_) => (200, subjectJson))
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

  testWidgets('a quick double tap opens one page, not two', (t) async {
    await pumpApp(t, prefs: const {'onboarding_done': true}, api: api());
    final at = t.getCenter(find.text('Mathematics').first);
    await t.tapAt(at);
    await t.tapAt(at);
    await settle(t);
    expect(find.byType(SubjectScreen, skipOffstage: false), findsOneWidget);
  });

  testWidgets('leaving sign-in while Google works closes nothing else', (
    t,
  ) async {
    final google = _SlowGoogle();
    final (_, c) = await pumpApp(
      t,
      prefs: const {'onboarding_done': true},
      api: api(),
      google: google,
    );
    final router = c.read(routerProvider);
    unawaited(router.push('/subject/1'));
    await settle(t);
    unawaited(router.push('/sign-in'));
    await settle(t);
    await t.tap(find.text(l.continueWithGoogle));
    await t.pump();
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.byType(SignInScreen), findsNothing);

    google.answer.complete('id-token');
    await settle(t);
    expect(find.byType(SubjectScreen), findsOneWidget);
  });
}
