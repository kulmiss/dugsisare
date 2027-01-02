import 'package:dugsisare/core/content/models.dart';
import 'package:dugsisare/core/files/download_manager.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

FakeApi api() => FakeApi()
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  ..on('GET', '/config', (_) => (200, configJson))
  ..on('GET', '/subjects/1', (_) => (200, subjectJson))
  ..on(
    'GET',
    '/quizzes/31',
    (_) => (
      200,
      {
        'id': 31,
        'subject_id': 1,
        'title': 'Algebra quick check',
        'is_premium': false,
        'time_limit_minutes': 5,
        'questions': [
          {
            'id': 1,
            'prompt': 'Solve for x:\n2x + 3 = 11',
            'options': ['x = 3', 'x = 4', 'x = 7', 'x = 8'],
            'correct_index': 1,
            'explanation': 'Take 3 from both sides to get 2x = 8, then divide by 2. So x = 4.',
          },
          {
            'id': 2,
            'prompt': 'What is 25% of 80?',
            'options': ['16', '20', '25', '32'],
            'correct_index': 1,
            'explanation': 'One quarter of 80 is 20.',
          },
        ],
      },
    ),
  );

ContentItem it(
  int id,
  int year, {
  bool premium = false,
  ContentKind kind = ContentKind.exam,
  String? title,
}) => ContentItem(
  kind: kind,
  id: id,
  subjectId: 1,
  subjectName: 'Mathematics',
  title: title ?? 'Mathematics $year',
  year: kind == ContentKind.exam ? year : null,
  isPremium: premium,
  isNew: false,
  size: 2400000,
);

final presetStates = {
  'exam:11': DownloadState(
    DownloadStatus.downloading,
    received: 1540000,
    total: 2400000,
    item: it(11, 2024),
  ),
  'exam:13': DownloadState(DownloadStatus.done, item: it(13, 2022)),
};

Future<void> shot(WidgetTester t, String name) => expectLater(
  find.byType(MaterialApp),
  matchesGoldenFile('phase3/$name.png'),
);

/// Grade 12 as it is on the server: one exam each, no textbooks.
final grade12Json = {
  'grades': [
    {
      'id': 5,
      'name': 'Grade 12',
      'subjects': [
        for (final (i, (name, icon)) in const [
          ('Mathematics', 'math'),
          ('Physics', 'physics'),
          ('Chemistry', 'chemistry'),
          ('Biology', 'biology'),
          ('English', 'language'),
          ('Arabic', 'language'),
          ('Islamic Studies', 'islamic'),
          ('History', 'history'),
          ('Geography', 'geography'),
        ].indexed)
          {
            'id': 41 + i,
            'name': name,
            'icon': icon,
            'exam_count': 1,
            'book_count': 0,
            'quiz_count': 1,
          },
      ],
    },
  ],
};

void main() {
  testWidgets('home, every Grade 12 subject', (t) async {
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api()..on('GET', '/catalog', (_) => (200, grade12Json)),
      screen: const Size(390, 1100),
    );
    await shot(t, 'home_grade12_light');
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    final m = mode.name;

    testWidgets('home $m', (t) async {
      await pumpApp(t, prefs: signedInPrefs, api: api(), themeMode: mode);
      await shot(t, 'home_$m');
    });

    testWidgets('subject $m', (t) async {
      await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api(),
        themeMode: mode,
        location: '/subject/1',
        overrides: [
          downloadManagerProvider.overrideWith(
            () => PresetDownloads(presetStates),
          ),
        ],
      );
      await shot(t, 'subject_$m');
    });

    testWidgets('quiz practice answered wrong $m', (t) async {
      await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api(),
        themeMode: mode,
        location: '/quiz/31',
      );
      await t.tap(find.text('Start quiz'));
      await settle(t);
      await t.tap(find.text('x = 3'));
      await settle(t);
      await shot(t, 'quiz_practice_$m');
    });

    testWidgets('quiz result $m', (t) async {
      await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api(),
        themeMode: mode,
        location: '/quiz/31',
      );
      await t.tap(find.text('Exam'));
      await t.tap(find.text('Start quiz'));
      await settle(t);
      await t.tap(find.text('x = 4'));
      await t.pump();
      await t.tap(find.text('Next question'));
      await settle(t);
      await t.tap(find.text('16'));
      await t.pump();
      await t.tap(find.text('Finish'));
      await settle(t);
      await shot(t, 'quiz_result_$m');
    });
  }

  testWidgets('quiz setup light', (t) async {
    await pumpApp(t, prefs: signedInPrefs, api: api(), location: '/quiz/31');
    await shot(t, 'quiz_setup_light');
  });

  testWidgets('downloads empty light', (t) async {
    await pumpApp(t, prefs: signedInPrefs, api: api(), location: '/downloads');
    await shot(t, 'downloads_empty_light');
  });

  testWidgets('premium file locked for free user, light', (t) async {
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(),
      location: '/subject/1',
      overrides: [premiumActiveProvider.overrideWithValue(false)],
    );
    expect(find.byIcon(Icons.lock_outline), findsWidgets);
  });
}
