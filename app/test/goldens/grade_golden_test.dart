import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

FakeApi _api() => FakeApi()
  ..on('GET', '/catalog', (_) => (200, fiveGradesJson))
  ..on('GET', '/config', (_) => (200, configWithExamJson));

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('grade question and sheet ${mode.name}', (t) async {
      await pumpApp(
        t,
        prefs: const {'onboarding_done': true},
        themeMode: mode,
        api: _api(),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('grade/question_${mode.name}.png'),
      );
      await t.tap(find.byKey(const Key('grade-chip-2')));
      await settle(t);
      await t.tap(find.byKey(const Key('grade-button')));
      await settle(t);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('grade/sheet_${mode.name}.png'),
      );
    });
  }
}
