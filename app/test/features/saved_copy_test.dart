import 'dart:async';
import 'dart:convert';

import 'package:dugsisare/core/content/content_repository.dart';
import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/core/widgets/skeleton.dart';
import 'package:dugsisare/features/gate/no_internet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

/// Mathematics as a phone saved it, with one exam called [title].
String copyWith(String title) => jsonEncode({
  ...subjectJson,
  'exams': [
    {...exam(99, 2019), 'title': title},
  ],
});

/// The exam list prints the title, so the old copy can be told from the new one.
const oldTitle = 'Mathematics 2019 old';
const sampleTitle = 'Mathematics 2025 Paper 1 (sample)';

Map<String, Object> phone(String title) => {
  ...signedInPrefs,
  'cache:/catalog': jsonEncode(catalogJson),
  'cache:/config': jsonEncode(configJson),
  'cache:/subjects/1': copyWith(title),
  'etag:/subjects/1': '"old"',
};

FakeApi server() => FakeApi()
  ..on('GET', '/config', (_) => (200, configJson))
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  ..on('GET', '/subjects/1', (_) => (200, subjectJson));

/// Frames only: no time for any network answer.
Future<void> frames(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('an old saved subject is replaced before it is opened', (
    t,
  ) async {
    final api = server();
    for (final id in [2, 3, 4, 5, 6]) {
      api.on('GET', '/subjects/$id', (_) => (200, {...subjectJson, 'id': id}));
    }
    final (_, c) = await pumpApp(t, prefs: phone(oldTitle), api: api);
    await settle(t);
    // From here the server is slow, so only what is on the phone can show.
    final slow = Completer<void>();
    api.hold = (_) => slow.future;
    unawaited(c.read(routerProvider).push('/subject/1'));
    await frames(t);
    expect(find.text(oldTitle), findsNothing);
    expect(find.byType(SkeletonRows), findsNothing);
    expect(find.text('Mathematics 2024'), findsOneWidget);
    slow.complete();
    await settle(t);
  });

  for (final (name, title) in [
    ('real exams show at once', oldTitle),
    ('sample exams never show, a skeleton does', sampleTitle),
  ]) {
    testWidgets('slow internet: saved $name', (t) async {
      final api = server();
      final slow = Completer<void>();
      api.hold = (o) => o.path == '/subjects/1' ? slow.future : null;
      final (_, c) = await pumpApp(t, prefs: phone(title), api: api);
      unawaited(c.read(routerProvider).push('/subject/1'));
      await frames(t);
      final real = title == oldTitle;
      expect(find.text(title), real ? findsOneWidget : findsNothing);
      expect(find.byType(SkeletonRows), real ? findsNothing : findsOneWidget);
      slow.complete();
      await settle(t);
      expect(find.text(title), findsNothing);
      expect(find.byType(SkeletonRows), findsNothing);
      expect(find.text('Mathematics 2024'), findsOneWidget);
    });
  }

  testWidgets('no internet: saved real exams stay', (t) async {
    await pumpApp(t, prefs: phone(oldTitle), location: '/subject/1');
    await settle(t);
    expect(find.text(oldTitle), findsOneWidget);
  });

  testWidgets('no internet: saved sample exams do not show', (t) async {
    await pumpApp(t, prefs: phone(sampleTitle), location: '/subject/1');
    await settle(t);
    expect(find.text(sampleTitle), findsNothing);
    expect(find.byType(NoInternetView), findsOneWidget);
  });

  testWidgets('a subject or quiz removed on the server leaves the phone', (
    t,
  ) async {
    final api = server()
      ..on('GET', '/subjects/1', (_) => (404, {'message': 'Gone'}))
      ..on('GET', '/quizzes/1', (_) => (404, {'message': 'Gone'}));
    final (_, c) = await pumpApp(
      t,
      prefs: {...phone(oldTitle), 'cache:/quizzes/1': jsonEncode(quizJson)},
      api: api,
      location: '/subject/1',
    );
    expect(find.text(oldTitle), findsNothing);
    final repo = c.read(contentRepositoryProvider);
    expect(repo.saved('/subjects/1'), isNull);
    c.read(routerProvider).go('/quiz/1');
    await settle(t);
    expect(repo.saved('/quizzes/1'), isNull);
  });

  testWidgets('a broken server does not remove the saved copy', (t) async {
    final api = server()..on('GET', '/subjects/1', (_) => (500, null));
    await pumpApp(t, prefs: phone(oldTitle), api: api, location: '/subject/1');
    expect(find.text(oldTitle), findsOneWidget);
  });

  testWidgets('the skeleton fits a small phone with large text, and stands '
      'still without animations', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    setPhoneSize(t, const Size(320, 568));
    await t.pumpWidget(
      themed(
        const Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [SkeletonGrid(), SkeletonRows(), SkeletonCards()],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle(); // would time out if they still moved
    expect(t.takeException(), isNull);
  });
}
