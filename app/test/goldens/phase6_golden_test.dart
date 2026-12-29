import 'dart:convert';

import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/premium_signer.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

FakeApi api() => FakeApi()
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  ..on('GET', '/config', (_) => (200, configWithExamJson))
  ..on('GET', '/progress', (_) => (200, progressJson))
  ..on('GET', '/notifications', (_) => (200, notificationsJson))
  ..on('GET', '/notifications/history', (_) => (200, notificationHistoryJson))
  ..on('GET', '/study-plan', (_) => (200, planJson()));

Future<void> shot(WidgetTester t, String name) => expectLater(
  find.byType(MaterialApp),
  matchesGoldenFile('phase6/$name.png'),
);

void main() {
  late PremiumSigner signer;
  setUpAll(() async => signer = await PremiumSigner.create());

  Future<void> open(
    WidgetTester t,
    String location, {
    ThemeMode mode = ThemeMode.light,
    bool premium = false,
  }) async {
    await pumpApp(
      t,
      prefs: {
        ...signedInPrefs,
        if (premium) 'premium_status': jsonEncode(await signer.sign()),
      },
      api: api(),
      themeMode: mode,
      location: location,
      overrides: [
        premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
      ],
    );
  }

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    final m = mode.name;
    testWidgets('progress $m', (t) async {
      await open(t, '/progress', mode: mode);
      await shot(t, 'progress_$m');
    });

    testWidgets('progress scores $m', (t) async {
      await open(t, '/progress', mode: mode);
      await scrollToCenter(t, find.text('BY SUBJECT'));
      await shot(t, 'progress_scores_$m');
    });

    testWidgets('study plan $m', (t) async {
      await open(t, '/study-plan', mode: mode, premium: true);
      await shot(t, 'study_plan_$m');
    });

    testWidgets('notifications $m', (t) async {
      await open(t, '/notifications', mode: mode);
      await shot(t, 'notifications_$m');
    });

    testWidgets('home with streak and countdown $m', (t) async {
      await open(t, '/home', mode: mode);
      await shot(t, 'home_streak_$m');
    });
  }

  testWidgets('progress with premium light', (t) async {
    await open(t, '/progress', premium: true);
    await shot(t, 'progress_premium_light');
  });

  testWidgets('profile badges and notifications light', (t) async {
    await open(t, '/profile');
    await scrollToCenter(t, find.text('NOTIFICATIONS'));
    await shot(t, 'profile_notifications_light');
  });
}
