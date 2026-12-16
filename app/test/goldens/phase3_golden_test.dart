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
  int year,
  int paper, {
  bool premium = false,
  ContentKind kind = ContentKind.exam,
  String? title,
}) => ContentItem(
  kind: kind,
  id: id,
  subjectId: 1,
  subjectName: 'Mathematics',
  title: title ?? 'Mathematics $year Paper $paper',
  year: kind == ContentKind.exam ? year : null,
  paper: kind == ContentKind.exam ? paper : null,
  isPremium: premium,
  isNew: false,
  size: 2400000,
);

final presetStates = {
  'exam:11': DownloadState(
    DownloadStatus.downloading,
    received: 1540000,
    total: 2400000,
    item: it(11, 2024, 1),
  ),
  'exam:13': DownloadState(DownloadStatus.done, item: it(13, 2023, 1)),
};

Future<void> shot(WidgetTester t, String name) => expectLater(
  find.byType(MaterialApp),
  matchesGoldenFile('phase3/$name.png'),
);

void main() {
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
