import 'package:dugsisare/features/auth/auth_controller.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
