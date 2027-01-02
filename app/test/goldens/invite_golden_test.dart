import 'dart:convert';
import 'dart:io';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/invite/invite_links.dart';
import 'package:dugsisare/features/invite/invites.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/fake_invite.dart';
import '../helpers/premium_signer.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

final l = AppLocalizationsEn();
final _picture = File('../backend/public/images/invite/study.png')
    .readAsBytesSync();
const _url = 'https://site.test/invite-picture/study.png';

void main() {
  late PremiumSigner signer;
  setUpAll(() async => signer = await PremiumSigner.create());

  Future<void> shot(
    WidgetTester t,
    String name,
    String path, {
    ThemeMode mode = ThemeMode.light,
    Map<String, Object> prefs = signedInPrefs,
    Map<String, Object?>? status,
    Object? extra,
    int questions = 0,
    String? tap,
    Size screen = phoneSize,
    double textScale = 1,
  }) async {
    final premium = await t.runAsync(
      () => signer.sign(until: '2026-12-17T09:00:00Z'),
    );
    final (_, c) = await pumpApp(
      t,
      prefs: {
        ...prefs,
        if (questions > 0) 'invite_answers:1': ['1', '2', '3'],
        if (prefs.containsKey('auth_user'))
          'premium_status': jsonEncode(premium),
      },
      themeMode: mode,
      screen: screen,
      textScale: textScale,
      api: FakeApi()
        ..on('GET', '/catalog', (_) => (200, catalogJson))
        ..on('GET', '/config', (_) => (200, inviteConfig(questions: questions)))
        ..on('GET', '/premium', (_) => (200, premium))
        ..on(
          'GET',
          '/invite',
          (_) => (200, status ?? inviteStatus(pictures: [_url])),
        )
        ..on('GET', _url, (_) => (200, _picture)),
      overrides: [
        inviteLinksProvider.overrideWithValue(FakeInviteLinks()),
        premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
      ],
      location: '/home',
    );
    if (path != '/home') {
      c.read(routerProvider).push(path, extra: extra);
      await settle(t);
      await settle(t);
    }
    if (tap != null) {
      await t.tap(find.text(tap));
      await settle(t);
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('invite/$name.png'),
    );
  }

  const rewarded = InviteAnswer('rewarded', friendDays: 3, inviterDays: 3);
  const score = (correct: 48, total: 55, exam: 'Biology 2025');
  const out = <String, Object>{'onboarding_done': true};

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    final m = mode.name;
    testWidgets(
      'invite $m',
      (t) => shot(t, 'invite_$m', '/invite', mode: mode),
    );
    testWidgets(
      'reward $m',
      (t) =>
          shot(t, 'reward_$m', '/invite-answer', mode: mode, extra: rewarded),
    );
    testWidgets(
      'invited $m',
      (t) => shot(t, 'invited_$m', '/invited', mode: mode, prefs: out),
    );
    testWidgets('home $m', (t) => shot(t, 'home_$m', '/home', mode: mode));
  }
  testWidgets(
    'limit reached',
    (t) => shot(
      t,
      'limit',
      '/invite',
      status: inviteStatus(earned: 30, joined: 11),
    ),
  );
  testWidgets(
    'signed out',
    (t) => shot(t, 'signed_out', '/invite', prefs: out),
  );
  testWidgets(
    'how it works',
    (t) => shot(t, 'how', '/invite', tap: l.inviteHow),
  );
  testWidgets(
    'pictures',
    (t) => shot(t, 'pictures', '/invite/pictures', extra: score),
  );
  testWidgets(
    'old student',
    (t) => shot(
      t,
      'old_student',
      '/invite-answer',
      extra: const InviteAnswer('old_student'),
    ),
  );
  testWidgets(
    'questions left',
    (t) => shot(t, 'questions', '/home', questions: 10),
  );
  testWidgets(
    'small phone, large text',
    (t) => shot(
      t,
      'large_text',
      '/invite',
      screen: const Size(320, 640),
      textScale: 1.6,
    ),
  );
}
