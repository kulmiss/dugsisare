import 'dart:convert';
import 'dart:io';

import 'package:dugsisare/core/content/models.dart';
import 'package:dugsisare/core/files/download_manager.dart';
import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/features/premium/premium_screen.dart';
import 'package:dugsisare/features/reader/reader_screen.dart';
import 'package:dugsisare/features/subject/exam_screen.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

final l = AppLocalizationsEn();

Map<String, Object?> solved(Map<String, Object?> exam, {bool premium = true}) =>
    {
      ...exam,
      'solution': {
        'title': '${exam['title']} solutions',
        'is_premium': premium,
        'is_new': false,
        'size': 4,
        'sha256': null,
      },
    };

FakeApi api({bool premium = true, Map<String, bool> features = const {}}) =>
    FakeApi()
      ..on('GET', '/catalog', (_) => (200, catalogJson))
      ..on(
        'GET',
        '/config',
        (_) => (200, {...configJson, 'features': features}),
      )
      ..on(
        'GET',
        '/subjects/1',
        (_) => (
          200,
          {
            ...subjectJson,
            'exams': [
              solved(exam(11, 2024, size: 4), premium: premium),
              {...exam(12, 2023, size: 4), 'solution': null},
            ],
          },
        ),
      )
      ..on('GET', '/files/exam/11', (_) => (200, utf8.encode('exam')))
      ..on('GET', '/files/exam/12', (_) => (200, utf8.encode('exam')))
      ..on('GET', '/files/solution/11', (_) => (200, utf8.encode('done')));

List<String> fileRequests(FakeApi a) => [
  for (final r in a.requests)
    if (r.path.startsWith('/files/')) r.path,
];

void main() {
  test('a solution has its own key, Premium and place among the switches', () {
    final e = ContentItem.fromJson(
      solved(exam(11, 2024)),
      ContentKind.exam,
      1,
      'Mathematics',
    );
    final s = e.solution!;
    expect((e.key, s.key), ('exam:11', 'solution:11'));
    expect((e.isPremium, s.isPremium), (false, true));
    expect((s.year, s.subjectId), (2024, 1));
    expect(
      ContentItem.fromJson(exam(1, 2020), ContentKind.exam, 1, 'M').solution,
      isNull,
    );
    final stored = ContentItem.fromStored(s.toJson());
    expect((stored.key, stored.title), (s.key, s.title));

    bool shows(Map<String, dynamic> f) =>
        AppFeatures.fromJson(f).showsKind(ContentKind.solution);
    expect(shows(const {}), isTrue);
    expect(shows(const {'solutions': false}), isFalse);
    // A solution helps with the quiz too, so it stays without the papers.
    expect(shows(const {'exams': false}), isTrue);
  });

  testWidgets(
    'only a solved exam has the button; free exam, Premium solutions',
    (t) async {
      final (a, c) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api(),
        location: '/subject/1/exam/12',
        overrides: [premiumActiveProvider.overrideWithValue(false)],
      );
      expect(find.byType(PaperRow), findsOneWidget);
      c.read(routerProvider).go('/subject/1/exam/11');
      await settle(t);
      expect(find.byType(PaperRow), findsNWidgets(2));
      await t.tap(find.text(l.solutions));
      await settle(t);
      expect(find.byType(PremiumScreen), findsOneWidget);
      expect(fileRequests(a), isEmpty);
    },
  );

  testWidgets('downloads its own file, opens it, and Downloads lists it', (
    t,
  ) async {
    final (a, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(premium: false),
      location: '/subject/1/exam/11',
    );
    await t.tap(find.text(l.solutions));
    await settle(t, rounds: 40);
    expect(fileRequests(a), ['/files/solution/11']);
    final dm = c.read(downloadManagerProvider.notifier);
    expect(dm.isDone('solution:11'), isTrue);
    expect(dm.isDone('exam:11'), isFalse);

    // The PDF view asks for a folder for its own cache.
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      paths,
      (_) async => Directory.systemTemp.path,
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        paths,
        null,
      ),
    );
    await t.tap(find.text(l.solutions));
    await settle(t);
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect(find.text('Mathematics 2024 solutions'), findsOneWidget);
    expect(find.text('Mathematics'), findsOneWidget);
  });

  testWidgets('a saved solution is in Downloads, under Exams', (t) async {
    final item = {
      ...exam(11, 2024),
      'title': 'Mathematics 2024 solutions',
      'kind': 'solution',
      'subject_id': 1,
      'subject_name': 'Mathematics',
    };
    await pumpApp(
      t,
      prefs: {
        ...signedInPrefs,
        'downloads_index': jsonEncode({
          'solution:11': {'item': item, 'bytes': 4, 'saved_at': '2026-12-01'},
          'textbook:21': {
            'item': {
              ...item,
              'kind': 'textbook',
              'id': 21,
              'title': 'Mathematics Student Book 4',
            },
            'bytes': 4,
            'saved_at': '2026-12-01',
          },
        }),
      },
      api: api(),
      location: '/downloads',
    );
    expect(find.text(l.solvedYearLabel), findsOneWidget);
    await t.tap(find.text(l.tabExams));
    await t.pump();
    expect(find.text('Mathematics 2024 solutions'), findsOneWidget);
    await t.tap(find.text(l.tabTextbooks));
    await t.pump();
    expect(find.text('Mathematics 2024 solutions'), findsNothing);
  });

  testWidgets('download all takes the solutions the student may open', (
    t,
  ) async {
    for (final premium in [true, false]) {
      final (a, _) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api(premium: premium),
        location: '/subject/1',
        overrides: [premiumActiveProvider.overrideWithValue(false)],
      );
      await t.ensureVisible(find.textContaining('Download all'));
      await t.pump();
      await t.tap(find.textContaining('Download all'));
      await settle(t, rounds: 60);
      expect(fileRequests(a), [
        '/files/exam/11',
        if (!premium) '/files/solution/11',
        '/files/exam/12',
      ]);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('switched off by the admin: no button', (t) async {
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(features: const {'solutions': false}),
      location: '/subject/1/exam/11',
    );
    expect(find.text(l.readExam), findsOneWidget);
    expect(find.text(l.solutions), findsNothing);
  });

  testWidgets('fits a small phone with the largest text', (t) async {
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(),
      location: '/subject/1/exam/11',
      screen: const Size(320, 568),
      textScale: 2,
    );
    await t.scrollUntilVisible(
      find.text(l.solutions),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(t.takeException(), isNull);
  });
}
