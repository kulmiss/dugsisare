import 'package:dugsisare/core/api/api_client.dart';
import 'package:dugsisare/core/content/content_repository.dart';
import 'package:dugsisare/core/storage/prefs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/sample_data.dart';

Future<(ProviderContainer, FakeApi)> setup() async {
  SharedPreferences.setMockInitialValues({});
  final sp = await SharedPreferences.getInstance();
  final api = FakeApi();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      dioProvider.overrideWithValue(api.dio()),
    ],
  );
  addTearDown(c.dispose);
  return (c, api);
}

void main() {
  test('catalog loads from the server and is kept for offline use', () async {
    final (c, api) = await setup();
    api.on('GET', '/catalog', (_) => (200, catalogJson));
    final repo = c.read(contentRepositoryProvider);

    final first = await repo.catalog();
    expect(first.subjects.map((s) => s.name).take(2), [
      'Mathematics',
      'Physics',
    ]);

    api.handlers.clear(); // now offline
    final offline = await repo.catalog();
    expect(offline.subjects.length, 6);
  });

  test('subject detail works offline after one visit', () async {
    final (c, api) = await setup();
    api.on('GET', '/subjects/1', (_) => (200, subjectJson));
    final repo = c.read(contentRepositoryProvider);
    await repo.subject(1);
    api.handlers.clear();
    final s = await repo.subject(1);
    expect(s.exams.first.title, 'Mathematics 2024 Paper 1');
    expect(s.exams.first.isNew, isTrue);
    expect(s.exams[3].isPremium, isTrue);
  });

  test('offline with nothing saved gives an offline error', () async {
    final (c, _) = await setup();
    await expectLater(
      c.read(contentRepositoryProvider).catalog(),
      throwsA(isA<ApiException>().having((e) => e.isOffline, 'offline', true)),
    );
  });

  test('server error falls back to the saved copy', () async {
    final (c, api) = await setup();
    api.on('GET', '/catalog', (_) => (200, catalogJson));
    final repo = c.read(contentRepositoryProvider);
    await repo.catalog();
    api.on('GET', '/catalog', (_) => (500, {'code': 'oops'}));
    expect((await repo.catalog()).subjects, isNotEmpty);
  });

  test(
    'a damaged saved quiz offline gives a clean error, not a crash',
    () async {
      SharedPreferences.setMockInitialValues({'cache:/quizzes/5': '{broken'});
      final sp = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(sp),
          dioProvider.overrideWithValue(FakeApi().dio()),
        ],
      );
      addTearDown(c.dispose);
      await expectLater(
        c.read(quizProvider(5).future),
        throwsA(isA<ApiException>()),
      );
    },
  );
}
