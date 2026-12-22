import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/premium_signer.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

/// The Premium check answers after the sign-in page has already closed.
class _SlowPremiumApi extends FakeApi {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    if (options.path == '/premium') {
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    return super.fetch(options, body, cancel);
  }
}

void main() {
  final l = AppLocalizationsEn();

  for (final from in ['/profile', '/sign-in']) {
    testWidgets('slow internet: signing in from $from still offers Premium', (
      t,
    ) async {
      final signer = (await t.runAsync(PremiumSigner.create))!;
      final off = await t.runAsync(
        () => signer.sign(active: false, until: null),
      );
      final api = _SlowPremiumApi()
        ..on('GET', '/config', (_) => (200, configJson))
        ..on('GET', '/catalog', (_) => (200, catalogJson))
        ..on('GET', '/premium', (_) => (200, off))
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
      final (_, c) = await pumpApp(
        t,
        prefs: {'onboarding_done': true},
        api: api,
        overrides: [
          premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
        ],
      );
      final router = c.read(routerProvider);
      from == '/profile' ? router.go(from) : router.push(from);
      await settle(t);
      await t.tap(find.text(l.continueWithGoogle).last);
      for (var i = 0; i < 6; i++) {
        await settle(t);
      }
      expect(find.text(l.signInFailed), findsNothing);
      expect(find.byKey(const Key('premium-screen')), findsOneWidget);
    });
  }
}
