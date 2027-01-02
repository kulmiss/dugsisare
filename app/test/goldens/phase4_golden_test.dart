import 'dart:convert';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/premium/payments.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/premium_signer.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

FakeApi api() => FakeApi()
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  ..on('GET', '/config', (_) => (200, configJson))
  ..on(
    'GET',
    '/payments',
    (_) => (
      200,
      {
        'payments': [
          payment(),
          payment(id: 6, status: 'failed', plan: 'monthly'),
        ],
      },
    ),
  );

Future<void> shot(WidgetTester t, String name) => expectLater(
  find.byType(MaterialApp),
  matchesGoldenFile('phase4/$name.png'),
);

void main() {
  late PremiumSigner signer;
  setUpAll(() async => signer = await PremiumSigner.create());

  Future<void> open(
    WidgetTester t,
    String location, {
    ThemeMode mode = ThemeMode.light,
    String? until,
    Object? extra,
  }) async {
    final prefs = <String, Object>{...signedInPrefs};
    if (until != null) {
      prefs['premium_status'] = jsonEncode(await signer.sign(until: until));
    }
    final (_, c) = await pumpApp(
      t,
      prefs: prefs,
      api: api(),
      themeMode: mode,
      location: extra == null ? location : '/profile',
      overrides: [
        premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
      ],
    );
    if (extra != null) {
      c.read(routerProvider).push(location, extra: extra);
      await settle(t);
    }
  }

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    final m = mode.name;
    testWidgets('premium $m', (t) async {
      await open(t, '/premium', mode: mode);
      await shot(t, 'premium_$m');
      await t.tap(find.text(AppLocalizationsEn().payWith(r'$8')));
      await settle(t);
      await t.enterText(find.byKey(const Key('wallet-number')), '61 234 5678');
      await t.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t);
      await shot(t, 'premium_number_$m');
    });

    testWidgets('profile with premium $m', (t) async {
      await open(t, '/profile', mode: mode, until: '2027-12-14T09:00:00Z');
      await shot(t, 'profile_premium_$m');
      await t.tap(find.byKey(const Key('theme-row')));
      await settle(t);
      await shot(t, 'profile_theme_$m');
    });

    testWidgets('profile signed out $m', (t) async {
      await pumpApp(
        t,
        prefs: const {'onboarding_done': true},
        api: api(),
        themeMode: mode,
        location: '/profile',
      );
      await shot(t, 'profile_signed_out_$m');
    });

    for (final page in ['account', 'help', 'notifications/settings']) {
      final name = page.replaceAll('/', '_');
      testWidgets('$name $m', (t) async {
        await open(t, '/$page', mode: mode);
        await shot(t, '${name}_$m');
      });
    }
  }

  testWidgets('profile without premium light', (t) async {
    await open(t, '/profile');
    await shot(t, 'profile_free_light');
  });

  testWidgets('home with renewal reminder light', (t) async {
    await open(t, '/home', until: '2026-12-17T08:00:00Z');
    await shot(t, 'home_reminder_light');
  });

  testWidgets('payment history light', (t) async {
    await open(t, '/payments');
    await shot(t, 'payment_history_light');
  });

  testWidgets('receipt light', (t) async {
    await open(
      t,
      '/payments/7',
      extra: Payment.fromJson(payment().cast<String, dynamic>()),
    );
    await shot(t, 'receipt_light');
  });
}
