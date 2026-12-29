import 'dart:io';

import 'package:dugsisare/features/auth/auth_controller.dart';
import 'package:dugsisare/features/region/region_controller.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';

final l = AppLocalizationsEn();

List<Object?> sent(FakeApi a) => [
  for (final r in a.requests)
    if (r.path == '/me/region') (r.data as Map)['region'],
];

void main() {
  test('the app and the server have the same regions', () {
    final php = File('../backend/app/Support/Regions.php').readAsStringSync();
    final onServer = {
      for (final m in RegExp(r"'(\w+)' => '([^']+)'").allMatches(php))
        m[1]!: m[2]!,
    };
    expect(onServer, regions);
    expect(onServer.keys, regions.keys); // the same order too
  });

  Future<(FakeApi, ProviderContainer)> signIn(
    WidgetTester t,
    Map<String, Object> prefs,
    String? onServer, {
    int putStatus = 200,
  }) async {
    final fake = FakeApi()
      ..on('PUT', '/me/region', (_) => (putStatus, <String, Object?>{}))
      ..on('POST', '/auth/logout', (_) => (204, null))
      ..on(
        'POST',
        '/auth/google',
        (_) => (
          200,
          {
            'token': 'x',
            'user': {
              'id': 1,
              'name': 'Amina',
              'email': 'a@example.com',
              'region': onServer,
            },
          },
        ),
      );
    final (_, c) = await pumpApp(
      t,
      prefs: {'onboarding_done': true, ...prefs},
      api: fake,
    );
    expect(sent(fake), isEmpty);
    await t.runAsync(
      () => c.read(authControllerProvider.notifier).signInWithGoogle(),
    );
    await settle(t);
    return (fake, c);
  }

  const picked = {'region': 'bari', 'region_unsent': true};

  testWidgets('a region picked before sign-in goes to the account', (t) async {
    final (fake, c) = await signIn(t, picked, 'gedo');
    expect(sent(fake), ['bari']);
    expect(c.read(regionChoiceProvider), 'bari');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('region_unsent'), isNull);
  });

  testWidgets('a new phone gets the region of the account', (t) async {
    final (fake, c) = await signIn(t, const {}, 'gedo');
    expect(sent(fake), isEmpty);
    expect(c.read(regionChoiceProvider), 'gedo');
  });

  testWidgets('a server error keeps the region for later', (t) async {
    await signIn(t, picked, null, putStatus: 500);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('region_unsent'), isTrue);
    expect(prefs.getString('region'), 'bari');
  });

  testWidgets('signing out forgets the region, so the next student does not '
      'get it', (t) async {
    final (_, c) = await signIn(t, picked, null);
    await t.runAsync(() => c.read(authControllerProvider.notifier).signOut());
    await settle(t);
    expect(c.read(regionChoiceProvider), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('region'), isNull);
  });

  testWidgets('the region can be changed in Profile', (t) async {
    final fake = FakeApi()
      ..on('PUT', '/me/region', (_) => (200, <String, Object?>{}));
    await pumpApp(t, prefs: signedInPrefs, api: fake, location: '/profile');
    await scrollToCenter(t, find.byKey(const Key('region-row')));
    expect(find.text(l.regionPick), findsOneWidget);
    await t.tap(find.byKey(const Key('region-row')));
    await settle(t);
    await t.tap(find.byKey(const Key('region-option-bakool')));
    await settle(t);
    expect(find.text('Bakool'), findsOneWidget);
    expect(sent(fake), ['bakool']);
  });
}
