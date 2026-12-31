import 'package:dugsisare/core/content/models.dart';
import 'package:dugsisare/core/files/download_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/solutions_test.dart' show solved;
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';
import 'phase3_golden_test.dart' show api;

void main() {
  final exams = [
    solved(exam(11, 2024, 1, isNew: true)),
    exam(12, 2024, 2, isNew: true),
    solved(exam(13, 2023, 1), premium: false),
  ];
  final saved = ContentItem.fromJson(
    exams.last,
    ContentKind.exam,
    1,
    'Mathematics',
  ).solution!;
  final states = {saved.key: DownloadState(DownloadStatus.done, item: saved)};

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('exams with solutions ${mode.name}', (t) async {
      await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api()
          ..on(
            'GET',
            '/subjects/1',
            (_) => (200, {...subjectJson, 'exams': exams}),
          ),
        themeMode: mode,
        location: '/subject/1',
        overrides: [
          downloadManagerProvider.overrideWith(() => PresetDownloads(states)),
        ],
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('solutions/exams_${mode.name}.png'),
      );
    });
  }
}
