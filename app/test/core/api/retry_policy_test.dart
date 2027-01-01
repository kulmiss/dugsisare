import 'package:dugsisare/core/api/api_client.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();

/// Riverpod retries a failed load by itself, up to 10 times over about 40 seconds,
/// and the screen shows a spinner the whole time. A refusal from the server
/// (sign-in, Premium, not found) never changes on a retry.
void main() {
  test('refusals are not retried; network trouble is, briefly', () {
    expect(apiRetry(0, ApiException('premium_required', 402)), isNull);
    expect(apiRetry(0, ApiException('http_404', 404)), isNull);
    expect(apiRetry(0, ApiException('offline')), isNotNull);
    expect(apiRetry(0, ApiException('http_503', 503)), isNotNull);
    expect(apiRetry(2, ApiException('offline')), isNull);
    expect(apiRetry(0, StateError('bug')), isNull);
  });

  testWidgets(
    'offline, first open of a subject: the error shows within seconds',
    (t) async {
      final api = FakeApi()..on('GET', '/catalog', (_) => (200, catalogJson));
      await pumpApp(t, prefs: signedInPrefs, api: api, location: '/subject/1');
      await t.pump(const Duration(seconds: 2));
      await settle(t);
      expect(find.text(l.noInternetTitle), findsOneWidget);
    },
  );
}
