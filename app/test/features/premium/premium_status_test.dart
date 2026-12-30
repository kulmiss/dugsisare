import 'dart:convert';

import 'package:dugsisare/core/api/api_client.dart';
import 'package:dugsisare/core/storage/prefs.dart';
import 'package:dugsisare/core/widgets/format.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/features/premium/premium_reminder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/premium_signer.dart';
import '../../helpers/pump_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PremiumSigner signer;
  setUpAll(() async => signer = await PremiumSigner.create());

  Future<(ProviderContainer, FakeApi)> make({
    Map<String, Object> prefs = signedInPrefs,
    DateTime? now,
    String? publicKey,
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    final sp = await SharedPreferences.getInstance();
    final api = FakeApi();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        dioProvider.overrideWithValue(api.dio()),
        clockProvider.overrideWithValue(() => now ?? fixedNow),
        premiumPublicKeyProvider.overrideWithValue(
          publicKey ?? signer.publicKeyB64,
        ),
      ],
    );
    addTearDown(c.dispose);
    return (c, api);
  }

  test('server says active: premium is on and the status is kept', () async {
    final (c, api) = await make();
    final signed = await signer.sign();
    api.on('GET', '/premium', (_) => (200, signed));

    await c.read(premiumControllerProvider.notifier).refresh();

    expect(c.read(premiumActiveProvider), isTrue);
    expect(
      c.read(premiumControllerProvider)!.until,
      DateTime.utc(2027, 12, 14, 9),
    );
    final kept = c.read(sharedPreferencesProvider).getString('premium_status');
    expect(jsonDecode(kept!), signed);
  });

  test('a changed payload with an old signature is refused', () async {
    final (c, api) = await make();
    final signed = await signer.sign(active: false);
    final forged = {
      'payload': (signed['payload'] as String).replaceFirst('false', 'true'),
      'signature': signed['signature'],
    };
    api.on('GET', '/premium', (_) => (200, forged));

    await c.read(premiumControllerProvider.notifier).refresh();

    expect(c.read(premiumActiveProvider), isFalse);
    expect(
      c.read(sharedPreferencesProvider).getString('premium_status'),
      isNull,
    );
  });

  test('a status for another user does not count', () async {
    final (c, api) = await make();
    final signed = await signer.sign(userId: 2);
    api.on('GET', '/premium', (_) => (200, signed));

    await c.read(premiumControllerProvider.notifier).refresh();

    expect(c.read(premiumActiveProvider), isFalse);
  });

  test('a hand-edited "premium" value on the phone is ignored', () async {
    final (c, _) = await make(
      prefs: {
        ...signedInPrefs,
        'premium_status': jsonEncode({
          'payload': jsonEncode({
            'user_id': 1,
            'active': true,
            'until': '2030-01-01T00:00:00Z',
            'issued_at': '2026-12-14T06:00:00Z',
          }),
          'signature': base64Encode(List.filled(64, 7)),
        }),
      },
    );
    await c.read(premiumControllerProvider.notifier).loadSaved();
    expect(c.read(premiumActiveProvider), isFalse);
  });

  group('offline', () {
    Future<ProviderContainer> savedThenOffline(
      DateTime now, {
      String? until,
    }) async {
      final signed = await signer.sign(until: until ?? '2027-12-14T09:00:00Z');
      final (c, _) = await make(
        now: now,
        prefs: {...signedInPrefs, 'premium_status': jsonEncode(signed)},
      );
      // No fake for GET /premium: the phone is offline.
      await c.read(premiumControllerProvider.notifier).refresh();
      return c;
    }

    test('keeps the last known status when there is no network', () async {
      final c = await savedThenOffline(fixedNow.add(const Duration(days: 10)));
      expect(c.read(premiumActiveProvider), isTrue);
    });

    test('stops after 30 days without checking in', () async {
      final c = await savedThenOffline(DateTime.utc(2027, 1, 13, 7));
      expect(c.read(premiumActiveProvider), isFalse);
    });

    test('never goes past the end date', () async {
      final c = await savedThenOffline(
        DateTime.utc(2026, 12, 20, 9, 1),
        until: '2026-12-20T09:00:00Z',
      );
      expect(c.read(premiumActiveProvider), isFalse);
    });

    test('turning the phone clock back does not help', () async {
      // Status was issued, then ended. The student sets the clock to before it.
      final c = await savedThenOffline(
        DateTime.utc(2026, 12, 1),
        until: '2026-12-14T05:00:00Z',
      );
      expect(c.read(premiumActiveProvider), isFalse);
    });
  });

  test(
    'a clock set back before a time the phone already saw does not help',
    () async {
      final signed = await signer.sign(until: '2026-12-20T09:00:00Z');
      final (c, _) = await make(
        now: DateTime.utc(2026, 12, 15),
        prefs: {
          ...signedInPrefs,
          'premium_status': jsonEncode(signed),
          'premium_seen_at': DateTime.utc(2026, 12, 21).millisecondsSinceEpoch,
        },
      );
      await c.read(premiumControllerProvider.notifier).refresh();
      expect(c.read(premiumActiveProvider), isFalse);
    },
  );

  test('a phone clock that was once wrong (ahead) does not lock out Premium after the server answers', () async {
    // The date was set to 2028 by mistake for a while, then put right.
    final (c, api) = await make(
      prefs: {
        ...signedInPrefs,
        'premium_seen_at': DateTime.utc(2028, 3, 1).millisecondsSinceEpoch,
      },
    );
    final signed = await signer.sign();
    api.on('GET', '/premium', (_) => (200, signed));

    await c.read(premiumControllerProvider.notifier).refresh();

    expect(c.read(premiumActiveProvider), isTrue);
    // A clock set back from here is still caught: the server's time is the new floor.
    expect(
      c.read(premiumControllerProvider.notifier).lastSeen,
      fixedNow.toUtc(),
    );
  });

  test('signing out clears premium on this phone', () async {
    final (c, api) = await make();
    final signed = await signer.sign();
    api.on('GET', '/premium', (_) => (200, signed));
    api.on('POST', '/auth/logout', (_) => (204, null));
    await c.read(premiumControllerProvider.notifier).refresh();
    expect(c.read(premiumActiveProvider), isTrue);

    await c.read(premiumControllerProvider.notifier).clear();

    expect(c.read(premiumActiveProvider), isFalse);
    expect(
      c.read(sharedPreferencesProvider).getString('premium_status'),
      isNull,
    );
  });

  test('with no public key in the build, nothing is trusted', () async {
    final (c, api) = await make(publicKey: '');
    final signed = await signer.sign();
    api.on('GET', '/premium', (_) => (200, signed));
    await c.read(premiumControllerProvider.notifier).refresh();
    expect(c.read(premiumActiveProvider), isFalse);
  });

  // In New York the night of 14 March 2027 is an hour shorter. CI runs in UTC, so check
  // it with: TZ=America/New_York flutter test <this file>
  test('days left are counted by date, also where the clocks change', () async {
    final (c, api) = await make(now: DateTime(2027, 3, 13, 9));
    final signed = await signer.sign(
      until: DateTime(2027, 3, 15, 12).toUtc().toIso8601String(),
      issuedAt: '2027-03-12T06:00:00Z',
    );
    api.on('GET', '/premium', (_) => (200, signed));
    await c.read(premiumControllerProvider.notifier).refresh();
    expect(c.read(premiumDaysLeftProvider), 2);
  });
}
