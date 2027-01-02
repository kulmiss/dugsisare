import 'package:dugsisare/features/auth/auth_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

void main() {
  testWidgets('a removed token (401) signs this phone out', (t) async {
    final api = FakeApi()
      ..on('GET', '/catalog', (_) => (200, catalogJson))
      ..on('GET', '/config', (_) => (200, configJson))
      ..on('GET', '/premium', (_) => (401, {'code': 'unauthenticated'}));
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api,
      realInterceptors: true,
    );
    expect(c.read(authControllerProvider), isA<SignedOut>());
  });

  testWidgets('signed out while the reminder time is being picked: the '
      'clock closes and Profile opens', (t) async {
    final (api, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      location: '/notifications/settings',
    );
    await scrollToCenter(t, find.byKey(const Key('reminder-time')));
    await t.tap(find.byKey(const Key('reminder-time')));
    await settle(t);
    await t.runAsync(c.read(authControllerProvider.notifier).forceSignedOut);
    await settle(t);
    expect(find.text('OK'), findsNothing);
    expect(find.byKey(const Key('reminder-time')), findsNothing);
    expect(find.byKey(const Key('region-row')), findsOneWidget);
    expect(api.requests.where((r) => r.method == 'PUT'), isEmpty);
  });
}
