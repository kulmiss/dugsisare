import 'dart:convert';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/core/theme/app_theme.dart';
import 'package:dugsisare/features/notifications/push_bridge.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/features/progress/badge_widgets.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/badges_data.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/premium_signer.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();
const confetti = Key('confetti');

FakeApi api({Object? badges, int status = 200}) => FakeApi()
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  ..on('GET', '/config', (_) => (200, configJson))
  ..on('GET', '/progress', (_) => (200, progressWithBadgesJson))
  ..on('GET', '/notifications', (_) => (200, notificationsJson))
  ..on('GET', '/notifications/history', (_) => (200, notificationHistoryJson))
  ..on('GET', '/quizzes/1', (_) => (200, quizJson))
  ..on('GET', '/badges', (_) => (status, badges ?? badgesJson()));

void main() {
  test('every badge has a name, words, a group and its own look', () {
    final list = (badgesJson()['badges']! as List).cast<Map<String, Object?>>();
    expect(list, hasLength(100));
    final names = <String>{}, looks = <Object>{};
    for (final b in list) {
      final key = b['key']! as String;
      names.add(l.badgeName(key));
      looks.add((badgeLook(key), badgeColor(key, dark: false)));
      expect(l.badgeName(key), isNotEmpty, reason: key);
      expect(
        l.badgeHow(b['counts']! as String, b['target']! as int, '7'),
        isNotEmpty,
        reason: key,
      );
      expect(l.badgeGroup(b['group']! as String), isNotEmpty, reason: key);
    }
    expect(names, hasLength(100));
    expect(looks, hasLength(100));
  });

  test('the icon and number are easy to read on every earned badge', () {
    for (final (dark, surface) in [
      (false, DsColors.light.surface),
      (true, DsColors.dark.surface),
    ]) {
      for (final b in (badgesJson()['badges']! as List).cast<Map>()) {
        final color = badgeColor(b['key'] as String, dark: dark);
        final a = color.computeLuminance() + 0.05;
        final z =
            badgeFill(color, surface, dark: dark).computeLuminance() + 0.05;
        expect(
          dark ? a / z : z / a,
          greaterThan(4.5),
          reason: '${b['key']}, dark: $dark',
        );
      }
    }
  });

  testWidgets('profile shows the number and opens the page', (t) async {
    await pumpApp(t, prefs: signedInPrefs, api: api(), location: '/profile');
    expect(find.text(l.badgesCount(5, 100)), findsOneWidget);
    expect(find.text('Steady Month'), findsOneWidget);
    await t.tap(find.byKey(const Key('badges-card')));
    await settle(t);
    expect(find.text(l.badgesTitle), findsOneWidget);
    expect(find.text(l.badgeGroup('streak')), findsOneWidget);
  });

  testWidgets('a server from before the badges: no badges on Profile', (
    t,
  ) async {
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api()..on('GET', '/progress', (_) => (200, progressJson)),
      location: '/profile',
    );
    expect(find.text(l.badgesLabel), findsNothing);
  });

  testWidgets('a tap says how to earn a badge and how far it is', (t) async {
    await pumpApp(t, prefs: signedInPrefs, api: api(), location: '/badges');
    await scrollToCenter(t, find.byKey(const Key('badge-questions_1000')));
    await t.tap(find.byKey(const Key('badge-questions_1000')));
    await settle(t);
    expect(find.text('Answer 1,000 questions.'), findsOneWidget);
    expect(find.text('320 of 1,000'), findsNWidgets(2));
    expect(find.text(l.seePremium), findsNothing);
  });

  testWidgets('a Premium badge is locked and leads to Premium', (t) async {
    await pumpApp(t, prefs: signedInPrefs, api: api(), location: '/badges');
    await scrollToCenter(t, find.byKey(const Key('badge-premium_start')));
    await t.tap(find.byKey(const Key('badge-premium_start')));
    await settle(t);
    await t.tap(find.text(l.seePremium));
    await settle(t);
    expect(find.text('Become a Premium student.'), findsNothing);
    expect(find.text(l.badgesTitle), findsNothing);
  });

  testWidgets('with Premium nothing is locked', (t) async {
    final signer = (await t.runAsync(PremiumSigner.create))!;
    final status = await t.runAsync(signer.sign);
    await pumpApp(
      t,
      prefs: {...signedInPrefs, 'premium_status': jsonEncode(status)},
      api: api(),
      location: '/badges',
      overrides: [
        premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
      ],
    );
    await scrollToCenter(t, find.byKey(const Key('badge-premium_start')));
    expect(find.byIcon(Icons.lock_outline), findsNothing);
  });

  testWidgets('confetti only when there are new badges since last time', (
    t,
  ) async {
    var earned = 5;
    final fake = api()
      ..on('GET', '/badges', (_) => (200, badgesJson(earned: earned)));
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: fake,
      location: '/home',
    );
    final router = c.read(routerProvider);
    Future<bool> visit() async {
      router.push('/badges');
      await settle(t);
      final played = find.byKey(confetti).evaluate().isNotEmpty;
      router.pop();
      await settle(t);
      return played;
    }

    expect(await visit(), isTrue);
    expect(await visit(), isFalse);
    earned = 6;
    expect(await visit(), isTrue);
    expect(await visit(), isFalse);
  });

  testWidgets('no confetti without badges, or with animations off', (t) async {
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(badges: badgesJson(earned: 0)),
      location: '/badges',
    );
    expect(find.byKey(confetti), findsNothing);

    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(t, prefs: signedInPrefs, api: api(), location: '/badges');
    expect(find.byKey(confetti), findsNothing);
  });

  testWidgets('offline the saved badges show', (t) async {
    await pumpApp(
      t,
      prefs: {...signedInPrefs, 'progress:badges:1': jsonEncode(badgesJson())},
      api: FakeApi(),
      location: '/badges',
    );
    expect(find.text(l.badgesCount(5, 100)), findsOneWidget);
  });

  testWidgets('the result of a quiz shows the badges it earned', (t) async {
    final (fake, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api()
        ..on(
          'POST',
          '/attempts',
          (_) => (
            201,
            {
              'attempt': {},
              'streak': {},
              'new_badges': ['exams_1', 'score_50', 'score_80', 'future_badge'],
            },
          ),
        ),
      location: '/home',
    );
    c.read(routerProvider).push('/quiz/1', extra: 'Mathematics');
    await settle(t);
    final asked = fake.requests
        .where((r) => r.path == '/notifications/history')
        .length;
    fake.on(
      'GET',
      '/progress',
      (_) => (
        200,
        {
          ...progressWithBadgesJson,
          'badges': {'earned': 8, 'total': 100, 'latest': <String>[]},
        },
      ),
    );
    for (final text in [l.startQuiz, '4', l.nextQuestion, '9', l.finish]) {
      await t.tap(find.text(text));
      await settle(t);
    }
    expect(find.text(l.newBadges(3)), findsOneWidget);
    expect(find.text('Great Score'), findsOneWidget);
    // Back on Home the list behind the bell is loaded again, so its dot shows.
    await t.tap(find.text(l.done));
    await settle(t);
    expect(
      fake.requests.where((r) => r.path == '/notifications/history').length,
      greaterThan(asked),
    );
  });

  testWidgets('practice without a result page says it in a message', (t) async {
    await pumpApp(t, prefs: signedInPrefs, api: api(), location: '/home');
    showNewBadges(const ['topics_1']);
    await settle(t, rounds: 1);
    expect(find.text(l.newBadgeNamed('Topic Starter')), findsOneWidget);
  });

  test('a badge notification opens the badges', () {
    expect(pushRoute(const {'type': 'badge'}), '/badges');
  });

  testWidgets('very large text on a small phone fits', (t) async {
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(),
      location: '/badges',
      screen: const Size(320, 568),
      textScale: 2,
    );
    final start = find.byKey(const Key('badge-premium_start'));
    await t.scrollUntilVisible(start, 800); // a very long page
    await scrollToCenter(t, start);
    await t.tap(start);
    await settle(t);
    expect(t.takeException(), isNull);
  });
}
