import 'dart:async';
import 'dart:convert';

import 'package:dugsisare/core/api/api_client.dart';
import 'package:dugsisare/core/content/content_repository.dart';
import 'package:dugsisare/core/content/models.dart';
import 'package:dugsisare/core/storage/prefs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

const physicsOnly = {
  'grades': [
    {
      'id': 1,
      'name': 'Grade 12',
      'subjects': [
        {
          'id': 2,
          'name': 'Physics',
          'icon': 'physics',
          'exam_count': 1,
          'book_count': 0,
          'quiz_count': 0,
        },
      ],
    },
  ],
};

Future<(ProviderContainer, FakeApi, SharedPreferences)> setup(
  Map<String, Object> prefs,
) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final api = FakeApi();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      dioProvider.overrideWithValue(api.dio()),
    ],
  );
  addTearDown(c.dispose);
  return (c, api, sp);
}

Future<void> idle() => Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  test('a saved copy is there at once, before any network answer', () async {
    final (c, api, _) = await setup({
      'cache:/catalog': jsonEncode(physicsOnly),
    });
    api.on('GET', '/catalog', (_) => (200, catalogJson));
    final first = c.read(catalogProvider);
    expect(first, isA<AsyncData<Catalog>>());
    expect(first.value!.subjects.single.name, 'Physics');
  });

  test(
    'the background check updates the screen when the server changed',
    () async {
      final (c, api, sp) = await setup({
        'cache:/catalog': jsonEncode(physicsOnly),
      });
      api.on('GET', '/catalog', (_) => (200, catalogJson));
      final sub = c.listen(catalogProvider, (_, _) {});
      addTearDown(sub.close);
      await idle();
      expect(c.read(catalogProvider).value!.subjects.length, greaterThan(1));
      expect(sp.getString('cache:/catalog'), jsonEncode(catalogJson));
      expect(api.requests.where((r) => r.path == '/catalog'), hasLength(1));
    },
  );

  test('an unchanged answer leaves the screen alone', () async {
    final (c, api, _) = await setup({
      'cache:/catalog': jsonEncode(catalogJson),
    });
    api.on('GET', '/catalog', (_) => (200, catalogJson));
    var changes = 0;
    final sub = c.listen(catalogProvider, (_, _) => changes++);
    addTearDown(sub.close);
    await idle();
    expect(api.requests, hasLength(1));
    expect(changes, 0);
  });

  test('offline: the saved copy stays and no error shows', () async {
    final (c, api, _) = await setup({
      'cache:/catalog': jsonEncode(physicsOnly),
    });
    final sub = c.listen(catalogProvider, (_, _) {});
    addTearDown(sub.close);
    await idle();
    await c.read(catalogProvider.notifier).reload();
    expect(c.read(catalogProvider).value!.subjects.single.name, 'Physics');
    expect(c.read(catalogProvider).hasError, isFalse);
  });

  test(
    'first open with no copy waits for the server; offline shows an error',
    () async {
      final (c, api, _) = await setup({});
      final sub = c.listen(catalogProvider, (_, _) {});
      addTearDown(sub.close);
      expect(c.read(catalogProvider).isLoading, isTrue);
      await idle();
      expect(c.read(catalogProvider).hasError, isTrue);
      api.on('GET', '/catalog', (_) => (200, catalogJson));
      await c.read(catalogProvider.notifier).reload();
      expect(c.read(catalogProvider).value!.subjects, isNotEmpty);
    },
  );

  test('a damaged saved copy is ignored and the server is asked', () async {
    final (c, api, _) = await setup({'cache:/catalog': '{not json'});
    api.on('GET', '/catalog', (_) => (200, catalogJson));
    final sub = c.listen(catalogProvider, (_, _) {});
    addTearDown(sub.close);
    expect(await c.read(catalogProvider.future), isA<Catalog>());
  });

  test('a saved copy this version cannot read is loaded again, not kept by a '
      '304', () async {
    final (c, api, _) = await setup({
      'cache:/catalog': jsonEncode({'subjects': <Object>[]}), // an older app
      'etag:/catalog': '"v1"',
    });
    api.on(
      'GET',
      '/catalog',
      (r) => r.headers['If-None-Match'] == '"v1"'
          ? (304, null)
          : (200, catalogJson),
    );
    final sub = c.listen(catalogProvider, (_, _) {});
    addTearDown(sub.close);
    expect(await c.read(catalogProvider.future), isA<Catalog>());
  });

  test('loading again during a slow check still gets the new list', () async {
    final (c, api, _) = await setup({
      'cache:/catalog': jsonEncode(physicsOnly),
    });
    api.on('GET', '/catalog', (_) => (200, catalogJson));
    final slow = Completer<void>();
    api.hold = (_) => slow.future;
    final sub = c.listen(catalogProvider, (_, _) {});
    addTearDown(sub.close);
    await idle();
    c.invalidate(catalogProvider);
    await idle();
    slow.complete();
    await idle();
    expect(c.read(catalogProvider).value!.subjects.length, greaterThan(1));
  });

  test(
    'config offline on first open falls back to defaults, all features on',
    () async {
      final (c, _, _) = await setup({});
      final config = await c.read(configProvider.future);
      expect(config.minAppVersion, AppConfig.fallback.minAppVersion);
      expect(c.read(featuresProvider).quizzes, isTrue);
    },
  );

  test('two checks at once send one request', () async {
    final (c, api, _) = await setup({'cache:/config': jsonEncode(configJson)});
    api.on('GET', '/config', (_) => (200, configJson));
    final sub = c.listen(configProvider, (_, _) {});
    addTearDown(sub.close);
    final n = c.read(configProvider.notifier);
    await Future.wait([n.reload(), n.revalidate(), n.reload()]);
    // The automatic check after start and these three share requests.
    expect(api.requests.length, lessThanOrEqualTo(2));
  });

  test('an unchanged list costs a 304, and the saved copy is used', () async {
    final (c, api, sp) = await setup({});
    var calls = 0;
    api.headers['GET /catalog'] = {'ETag': '"v1"'};
    api.on('GET', '/catalog', (o) {
      calls++;
      return o.headers['If-None-Match'] == '"v1"'
          ? (304, null)
          : (200, catalogJson);
    });
    final repo = c.read(contentRepositoryProvider);
    final first = await repo.fetch('/catalog');
    expect(sp.getString('etag:/catalog'), '"v1"');
    final second = await repo.fetch('/catalog');
    expect(calls, 2);
    expect(api.requests.last.headers['If-None-Match'], '"v1"');
    expect(second.raw, first.raw);

    // No saved copy: no ETag is sent, so the full list comes back.
    await sp.remove('cache:/catalog');
    await repo.fetch('/catalog');
    expect(api.requests.last.headers['If-None-Match'], isNull);
  });

  testWidgets('coming back to the app checks the switches again', (t) async {
    var off = <String, bool>{};
    final api = FakeApi()
      ..on('GET', '/catalog', (_) => (200, catalogJson))
      ..on('GET', '/config', (_) => (200, {...configJson, 'features': off}));
    final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: api);
    expect(c.read(featuresProvider).quizzes, isTrue);
    off = {'quizzes': false};
    void leaveAndComeBack() {
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
    }

    int configCalls() => api.requests.where((r) => r.path == '/config').length;
    final before = configCalls();
    // Straight back (within 30 seconds): nothing is sent.
    leaveAndComeBack();
    await settle(t);
    expect(configCalls(), before);
    expect(c.read(featuresProvider).quizzes, isTrue);

    // Later: the check runs and the switch is picked up.
    CachedController.resumeGap = Duration.zero;
    addTearDown(() => CachedController.resumeGap = const Duration(seconds: 30));
    leaveAndComeBack();
    await settle(t);
    expect(configCalls(), before + 1);
    expect(c.read(featuresProvider).quizzes, isFalse);
  });

  testWidgets('pull to refresh on Home asks the server again', (t) async {
    final api = FakeApi()
      ..on('GET', '/catalog', (_) => (200, physicsOnly))
      ..on('GET', '/config', (_) => (200, configJson));
    await pumpApp(t, prefs: signedInPrefs, api: api);
    expect(find.text('Mathematics'), findsNothing);
    api.on('GET', '/catalog', (_) => (200, catalogJson));
    await t.fling(find.text('Physics'), const Offset(0, 400), 1000);
    await settle(t);
    expect(find.text('Mathematics'), findsOneWidget);
  });

  group('a slow connection does not hold up pull to refresh on Home', () {
    /// Pulls, then counts how long the spinner stays, in tenths of a second.
    Future<double> pull(WidgetTester t) async {
      await t.fling(find.text('Physics'), const Offset(0, 400), 1000);
      await t.pump();
      var tenths = 0;
      while (find.byType(RefreshProgressIndicator).evaluate().isNotEmpty &&
          tenths < 600) {
        await t.pump(const Duration(milliseconds: 100));
        tenths++;
      }
      return tenths / 10;
    }

    Future<FakeApi> open(WidgetTester t) async {
      final api = FakeApi()
        ..on('GET', '/catalog', (_) => (200, physicsOnly))
        ..on('GET', '/config', (_) => (200, configJson))
        ..on(
          'GET',
          '/notifications/history',
          (_) => (200, {'notifications': []}),
        );
      await pumpApp(t, prefs: signedInPrefs, api: api);
      api.on('GET', '/catalog', (_) => (200, catalogJson));
      return api;
    }

    testWidgets('it does not wait for the notifications', (t) async {
      final api = await open(t);
      api.hold = (o) => Future<void>.delayed(
        Duration(seconds: o.path == '/notifications/history' ? 20 : 0),
      );
      api.requests.clear();
      expect(await pull(t), lessThan(2));
      expect(find.text('Mathematics'), findsOneWidget);
      expect(
        api.requests.map((r) => r.path),
        contains('/notifications/history'),
      );
      await t.pump(const Duration(seconds: 30));
    });

    testWidgets('it stops after 3 seconds, and the answer still shows', (
      t,
    ) async {
      final api = await open(t);
      api.hold = (_) => Future<void>.delayed(const Duration(seconds: 20));
      expect(await pull(t), inInclusiveRange(3, 5));
      api.hold = null; // for what the app asks once the new subjects are there
      expect(find.text('Mathematics'), findsNothing);
      await t.pump(const Duration(seconds: 20));
      await settle(t);
      expect(find.text('Mathematics'), findsOneWidget);
    });
  });
}
