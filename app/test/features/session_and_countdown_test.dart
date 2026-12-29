import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:dugsisare/core/api/api_client.dart';
import 'package:dugsisare/core/storage/prefs.dart';
import 'package:dugsisare/core/storage/secure_store.dart';
import 'package:dugsisare/features/auth/auth_controller.dart';
import 'package:dugsisare/features/auth/auth_models.dart';
import 'package:dugsisare/features/notifications/push_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

/// A phone whose keystore cannot be read (this happens after some system updates).
class _BrokenStore extends MemorySecureStore {
  @override
  Future<String?> read(String key) async => throw Exception('keystore');
}

Future<ProviderContainer> _container(FakeApi api, SecureStore store) async {
  SharedPreferences.setMockInitialValues(signedInPrefs);
  final sp = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      secureStoreProvider.overrideWithValue(store),
      httpAdapterProvider.overrideWithValue(api),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  testWidgets('the countdown is gone the day after the exam', (t) async {
    for (final (now, shown) in [
      (DateTime(2027, 5, 20, 9), true),
      (DateTime(2027, 5, 21, 9), false),
    ]) {
      for (final page in ['/home', '/progress']) {
        await pumpApp(
          t,
          prefs: {
            ...signedInPrefs,
            'cache:/config': jsonEncode(configWithExamJson),
            'progress:1:1': jsonEncode(progressJson),
          },
          api: FakeApi()..on('GET', '/catalog', (_) => (200, catalogJson)),
          location: page,
          now: now,
        );
        expect(
          find.byKey(const Key('exam-countdown')),
          shown ? findsOneWidget : findsNothing,
          reason: '$page on $now',
        );
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  test('initials of a name that starts with an emoji are whole characters', () {
    const u = AppUser(id: 1, name: '😀Amina 🇸🇴Hassan', email: 'a@b.co');
    expect(u.initials, '😀🇸🇴');
  });

  testWidgets('a student with an emoji name can open Home', (t) async {
    await pumpApp(
      t,
      prefs: {
        ...signedInPrefs,
        'auth_user': jsonEncode({
          'id': 1,
          'name': '😀 Amina',
          'email': 'a@b.c',
        }),
      },
      location: '/home',
    );
    expect(t.takeException(), isNull);
    expect(find.text('😀A'), findsOneWidget);
  });

  test('a late refusal of the old sign-in does not end the new one', () async {
    final store = MemorySecureStore({'api_token': 'old'});
    final api = FakeApi();
    final c = await _container(api, store);
    api.on('GET', '/progress', (_) {
      // The student signs in again while the old request is still on its way.
      unawaited(store.write('api_token', 'new'));
      return (401, {'message': 'Unauthenticated.'});
    });
    await expectLater(
      c.read(dioProvider).get<void>('/progress'),
      throwsA(isA<DioException>()),
    );
    await Future<void>.delayed(Duration.zero);
    expect(await store.readToken(), 'new');
    expect(c.read(authControllerProvider), isA<SignedIn>());
  });

  test(
    'an unreadable keystore does not leave requests waiting forever',
    () async {
      final api = FakeApi()..on('GET', '/catalog', (_) => (200, catalogJson));
      final c = await _container(api, _BrokenStore());
      final res = await c
          .read(dioProvider)
          .get<Map<String, dynamic>>('/catalog')
          .timeout(const Duration(seconds: 2));
      expect(res.statusCode, 200);
    },
  );

  test('starting push twice at the same time listens for taps once', () async {
    var inits = 0;
    final push = FirebasePushService(
      init: () async {
        inits++;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      },
    );
    await Future.wait([push.start(), push.start()]);
    await push.start();
    expect(inits, 1);
  });
}
