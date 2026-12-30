import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dugsisare/core/api/api_client.dart';
import 'package:dugsisare/core/storage/prefs.dart';
import 'package:dugsisare/core/storage/secure_store.dart';
import 'package:dugsisare/features/auth/auth_controller.dart';
import 'package:dugsisare/features/auth/google_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_api.dart';

class FakeGoogleAuth implements GoogleAuth {
  int signOuts = 0;
  @override
  Future<String> getIdToken() async => 'google-id-token';
  @override
  Future<void> signOut() async => signOuts++;
}

/// Takes the request and never answers, like a very bad connection.
class _SilentServer implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) => Completer<ResponseBody>().future;
  @override
  void close({bool force = false}) {}
}

Future<(ProviderContainer, FakeApi, MemorySecureStore)> setup({
  Map<String, Object> prefs = const {},
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final api = FakeApi();
  final store = MemorySecureStore();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      secureStoreProvider.overrideWithValue(store),
      dioProvider.overrideWithValue(api.dio()),
      googleAuthProvider.overrideWithValue(FakeGoogleAuth()),
      deviceModelProvider.overrideWithValue(() async => 'Test Phone'),
    ],
  );
  addTearDown(c.dispose);
  return (c, api, store);
}

void main() {
  test(
    'sign-in sends the Google ID token to the server and keeps the API token',
    () async {
      final (c, api, store) = await setup();
      api.on(
        'POST',
        '/auth/google',
        (o) => (
          200,
          {
            'token': 'api-token-1',
            'user': {'id': 1, 'name': 'Amina Hassan', 'email': 'a@x.com'},
          },
        ),
      );

      await c.read(authControllerProvider.notifier).signInWithGoogle();

      final sent = api.requests.single.data as Map;
      expect(sent['id_token'], 'google-id-token');
      expect(sent['device_model'], 'Test Phone');
      expect(sent['device_id'], isNotEmpty);
      expect(await store.readToken(), 'api-token-1');
      final s = c.read(authControllerProvider);
      expect(s, isA<SignedIn>());
      expect((s as SignedIn).user.firstName, 'Amina');
    },
  );

  test('the device id stays the same across sign-ins', () async {
    final (c, api, _) = await setup();
    api.on(
      'POST',
      '/auth/google',
      (o) => (
        200,
        {
          'token': 't',
          'user': {'id': 1, 'name': 'A', 'email': 'a@x.com'},
        },
      ),
    );
    final n = c.read(authControllerProvider.notifier);
    await n.signInWithGoogle();
    await n.signInWithGoogle();
    expect(
      (api.requests[0].data as Map)['device_id'],
      (api.requests[1].data as Map)['device_id'],
    );
  });

  test('a banned account gets an error and stays signed out', () async {
    final (c, api, store) = await setup();
    api.on('POST', '/auth/google', (o) => (403, {'code': 'banned'}));
    await expectLater(
      c.read(authControllerProvider.notifier).signInWithGoogle(),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'banned')),
    );
    expect(c.read(authControllerProvider), isA<SignedOut>());
    expect(await store.readToken(), isNull);
  });

  test('sign-out clears the token even when offline', () async {
    final (c, _, store) = await setup(
      prefs: {'auth_user': '{"id":1,"name":"A","email":"a@x.com"}'},
    );
    await store.write('api_token', 'old');
    expect(c.read(authControllerProvider), isA<SignedIn>());

    await c.read(authControllerProvider.notifier).signOut();

    expect(c.read(authControllerProvider), isA<SignedOut>());
    expect(await store.readToken(), isNull);
  });

  test('sign-out does not wait long for a server that never answers', () async {
    SharedPreferences.setMockInitialValues({
      'auth_user': '{"id":1,"name":"A","email":"a@x.com"}',
    });
    final store = MemorySecureStore({'api_token': 'old'});
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
        secureStoreProvider.overrideWithValue(store),
        dioProvider.overrideWithValue(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = _SilentServer(),
        ),
        googleAuthProvider.overrideWithValue(FakeGoogleAuth()),
      ],
    );
    addTearDown(c.dispose);
    await c
        .read(authControllerProvider.notifier)
        .signOut()
        .timeout(const Duration(seconds: 8));
    expect(c.read(authControllerProvider), isA<SignedOut>());
    expect(await store.readToken(), isNull);
  });

  test(
    'a 401 from the server signs this phone out (token removed by admin)',
    () async {
      final (c, api, store) = await setup(
        prefs: {'auth_user': '{"id":1,"name":"A","email":"a@x.com"}'},
      );
      await store.write('api_token', 'old');
      api.on('GET', '/me', (_) => (401, {'message': 'Unauthenticated.'}));
      final c2 = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(
            c.read(sharedPreferencesProvider),
          ),
          secureStoreProvider.overrideWithValue(store),
          httpAdapterProvider.overrideWithValue(api),
        ],
      );
      addTearDown(c2.dispose);
      expect(c2.read(authControllerProvider), isA<SignedIn>());
      await expectLater(c2.read(dioProvider).get('/me'), throwsA(anything));
      await Future<void>.delayed(Duration.zero);
      expect(c2.read(authControllerProvider), isA<SignedOut>());
      expect(await store.readToken(), isNull);
    },
  );

  test(
    'a phone that lost its token signs out, not "could not load" forever',
    () async {
      // Android can empty the keystore, for example after a repair or a system update.
      final (c, api, store) = await setup(
        prefs: {'auth_user': '{"id":1,"name":"A","email":"a@x.com"}'},
      );
      api.on('GET', '/me', (_) => (401, {'message': 'Unauthenticated.'}));
      final c2 = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(
            c.read(sharedPreferencesProvider),
          ),
          secureStoreProvider.overrideWithValue(store),
          httpAdapterProvider.overrideWithValue(api),
        ],
      );
      addTearDown(c2.dispose);
      expect(c2.read(authControllerProvider), isA<SignedIn>());
      await expectLater(c2.read(dioProvider).get('/me'), throwsA(anything));
      await Future<void>.delayed(Duration.zero);
      expect(c2.read(authControllerProvider), isA<SignedOut>());
    },
  );
}
