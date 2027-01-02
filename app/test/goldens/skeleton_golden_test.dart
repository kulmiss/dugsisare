import 'dart:async';

import 'package:dugsisare/app.dart';
import 'package:dugsisare/core/router/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

/// Nothing saved yet and a slow connection.
void main() {
  for (final (page, path) in [
    ('home', '/catalog'),
    ('subject', '/subjects/1'),
    ('exam', '/subjects/1'),
  ]) {
    for (final b in Brightness.values) {
      testWidgets('skeleton $page ${b.name}', (t) async {
        t.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
        final slow = Completer<void>();
        final api = FakeApi()
          ..on('GET', '/config', (_) => (200, configJson))
          ..on('GET', '/catalog', (_) => (200, catalogJson))
          ..on('GET', '/subjects/1', (_) => (200, subjectJson))
          ..hold = (o) => o.path == path ? slow.future : null;
        final (_, c) = await pumpApp(
          t,
          prefs: signedInPrefs,
          themeMode: ThemeMode.values.byName(b.name),
          api: api,
        );
        if (page != 'home') {
          unawaited(
            c
                .read(routerProvider)
                .push(page == 'exam' ? '/subject/1/exam/11' : '/subject/1'),
          );
          await settle(t);
        }
        await expectLater(
          find.byType(DugsiApp),
          matchesGoldenFile('skeleton/${page}_${b.name}.png'),
        );
        slow.complete();
        await settle(t);
      });
    }
  }
}
