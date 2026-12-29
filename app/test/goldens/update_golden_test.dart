import 'package:dugsisare/features/update/app_updater.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/fake_updater.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('restart bar ${mode.name}', (t) async {
      await pumpApp(
        t,
        prefs: signedInPrefs,
        api: FakeApi()
          ..on('GET', '/catalog', (_) => (200, catalogJson))
          ..on('GET', '/config', (_) => (200, configJson)),
        themeMode: mode,
        updater: FakeUpdater(
          const PlayUpdate(versionCode: 5, downloaded: true),
        ),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('update/restart_bar_${mode.name}.png'),
      );
    });
  }
}
