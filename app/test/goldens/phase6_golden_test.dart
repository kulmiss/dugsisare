import 'dart:convert';

import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/badges_data.dart';
import '../helpers/fake_api.dart';
import '../helpers/premium_signer.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

FakeApi api() => FakeApi()
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  ..on('GET', '/config', (_) => (200, configWithExamJson))
  ..on('GET', '/progress', (_) => (200, progressWithBadgesJson))
  ..on('GET', '/notifications', (_) => (200, notificationsJson))
  ..on('GET', '/notifications/history', (_) => (200, notificationHistoryJson))
  ..on(
    'GET',
    '/badges',
    (_) => (
      200,
      badgesJson(
        keys: [
          'streak_2',
          'streak_4',
          'days_3',
          'days_7',
          'questions_50',
          'questions_100',
          'questions_250',
          'correct_25',
          'correct_100',
          'exams_1',
          'exams_3',
          'score_50',
          'score_60',
          'score_70',
          'timed_1',
          'pass_1',
          'subjects_2',
          'good_subjects_2',
          'one_subject_100',
          'topics_1',
          'mistakes_1',
          'evening',
          'friday',
          'better_10',
          'premium_start',
        ],
      ),
    ),
  )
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
    int? seenBadges,
  }) async {
    await pumpApp(
      t,
      prefs: {
        ...signedInPrefs,
        'badges_seen:1': ?seenBadges,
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

    // Seen before, so no confetti in these.
    testWidgets('badges $m', (t) async {
      await open(t, '/badges', mode: mode, seenBadges: 100);
      await shot(t, 'badges_$m');
      await scrollToCenter(t, find.byKey(const Key('badge-top_3')));
      await shot(t, 'badges_middle_$m');
      await scrollToCenter(t, find.byKey(const Key('badge-premium_6')));
      await shot(t, 'badges_premium_$m');
    });

    testWidgets('profile badges $m', (t) async {
      await open(t, '/profile', mode: mode);
      await shot(t, 'profile_badges_$m');
    });

    testWidgets('home with streak and countdown $m', (t) async {
      await open(t, '/home', mode: mode);
      await shot(t, 'home_streak_$m');
    });
  }

  testWidgets('a badge and how to earn it', (t) async {
    await open(t, '/badges', seenBadges: 100);
    await t.tap(find.byKey(const Key('badge-streak_8')));
    await settle(t);
    await shot(t, 'badge_sheet_light');
  });

  testWidgets('confetti for new badges', (t) async {
    await open(t, '/badges');
    // Every round of settle() is a fixed step, so the paper is always at the same place.
    await shot(t, 'badges_confetti_light');
  });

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
