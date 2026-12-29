import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

void main() {
  final l = AppLocalizationsEn();
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('welcome grade and region ${mode.name}', (t) async {
      Future<void> golden(String name) => expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('welcome/${name}_${mode.name}.png'),
      );
      await pumpApp(
        t,
        themeMode: mode,
        api: FakeApi()..on('GET', '/catalog', (_) => (200, fiveGradesJson)),
      );
      await t.tap(find.text(l.skip));
      await settle(t);
      await golden('grade_empty');
      await t.tap(find.text('Grade 12'));
      await settle(t);
      await golden('grade');
      await t.tap(find.text(l.next));
      await settle(t);
      await t.tap(find.text('Banaadir'));
      await settle(t);
      await golden('region');
    });

    testWidgets('welcome with no grade yet ${mode.name}', (t) async {
      await pumpApp(
        t,
        themeMode: mode,
        api: FakeApi()..on('GET', '/catalog', (_) => (200, onlyGrades({}))),
      );
      await t.tap(find.text(l.skip));
      await settle(t);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('welcome/grade_none_${mode.name}.png'),
      );
    });
  }
}
