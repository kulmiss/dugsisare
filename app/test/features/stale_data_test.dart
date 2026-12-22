import 'dart:async';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/auth/auth_controller.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/features/progress/progress_repository.dart';
import 'package:dugsisare/features/quiz/quiz_screens.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/premium_signer.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

/// Screens that kept showing old data while the app stayed open.
void main() {
  final l = AppLocalizationsEn();

  testWidgets('the study plan opens by itself after buying Premium', (t) async {
    final signer = (await t.runAsync(PremiumSigner.create))!;
    final off = await t.runAsync(() => signer.sign(active: false, until: null));
    final on = await t.runAsync(signer.sign);
    var premium = false;
    final api = FakeApi()
      ..on('GET', '/config', (_) => (200, configJson))
      ..on('GET', '/premium', (_) => (200, premium ? on : off))
      ..on(
        'GET',
        '/study-plan',
        (_) =>
            premium ? (200, planJson()) : (402, {'code': 'premium_required'}),
      );
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api,
      overrides: [
        premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
      ],
    );
    unawaited(c.read(routerProvider).push('/study-plan'));
    await settle(t);
    expect(find.text(l.dailyGoalLabel), findsNothing);
    premium = true;
    unawaited(c.read(premiumControllerProvider.notifier).refresh());
    await settle(t);
    expect(find.text(l.couldNotLoad), findsNothing);
    expect(find.text(l.dailyGoalLabel), findsOneWidget);
  });

  testWidgets('a corrected quiz shows without restarting the app', (t) async {
    var title = 'Old title';
    final api = FakeApi()
      ..on('GET', '/config', (_) => (200, configJson))
      ..on('GET', '/catalog', (_) => (200, catalogJson))
      ..on(
        'GET',
        '/quizzes/1',
        (_) => (200, {...quizJson, 'is_premium': false, 'title': title}),
      );
    final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: api);
    final router = c.read(routerProvider);
    unawaited(router.push('/quiz/1'));
    await settle(t);
    expect(find.text('Old title'), findsOneWidget);
    router.pop();
    await settle(t);
    title = 'New title';
    unawaited(router.push('/quiz/1'));
    await settle(t);
    expect(find.text('New title'), findsOneWidget);
  });

  testWidgets('quizzes done offline are sent when the app is opened again', (
    t,
  ) async {
    var online = false;
    final api = FakeApi()
      ..on('GET', '/config', (_) => (200, configJson))
      ..on('GET', '/progress', (_) => (online ? 200 : 503, progressJson))
      ..on('POST', '/attempts', (_) => (online ? 201 : 503, {}));
    final (_, c) = await pumpApp(
      t,
      prefs: {
        ...signedInPrefs,
        'pending_attempts:1': ['{"client_id":"a","quiz_id":1}'],
      },
      api: api,
    );
    expect(c.read(progressRepositoryProvider).pending(), hasLength(1));
    online = true;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await t.pump(const Duration(minutes: 1));
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(t);
    expect(c.read(progressRepositoryProvider).pending(), isEmpty);
  });

  testWidgets('the next student on the phone does not see old scores', (
    t,
  ) async {
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      realInterceptors: true,
    );
    await c.read(quizScoresProvider).record(1, 9);
    expect(c.read(quizScoresProvider).best(1), 9);
    await t.runAsync(c.read(authControllerProvider.notifier).signOut);
    await settle(t);
    expect(c.read(quizScoresProvider).best(1), isNull);
  });
}
