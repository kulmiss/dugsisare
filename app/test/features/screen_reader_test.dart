import 'dart:async';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

/// For students who use TalkBack, which reads buttons out loud.
void main() {
  final l = AppLocalizationsEn();
  FakeApi api() => FakeApi()
    ..on('GET', '/config', (_) => (200, configWithExamJson))
    ..on('GET', '/catalog', (_) => (200, catalogJson))
    ..on('GET', '/subjects/1', (_) => (200, subjectJson))
    ..on('GET', '/progress', (_) => (200, progressJson))
    ..on('GET', '/quizzes/1', (_) => (200, quizJson));

  for (final (path, prefs) in [
    ('/home', signedInPrefs),
    ('/subject/1', signedInPrefs),
    ('/quiz/1', signedInPrefs),
    ('/quiz/1', const {'onboarding_done': true}),
    ('/sign-in', const {'onboarding_done': true}),
  ]) {
    testWidgets('every button on $path has a name (${prefs.length})', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      final (_, c) = await pumpApp(t, prefs: prefs, api: api());
      if (path != '/home') {
        unawaited(c.read(routerProvider).push(path));
        await settle(t);
      }
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }

  testWidgets('the back button is not read as one with the page title', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: api());
    unawaited(c.read(routerProvider).push('/quiz/1'));
    await settle(t);
    expect(find.bySemanticsLabel('Back'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('tabs, filters and theme say which one is chosen', (t) async {
    final handle = t.ensureSemantics();
    final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: api());
    Matcher chosen(bool yes) => isSemantics(isButton: true, isSelected: yes);

    unawaited(c.read(routerProvider).push('/subject/1'));
    await settle(t);
    expect(t.getSemantics(find.text(l.tabExams)), chosen(true));
    expect(t.getSemantics(find.text(l.tabTopics)), chosen(false));

    c.read(routerProvider).go('/profile');
    await settle(t);
    final theme = find.byKey(const Key('theme-row'));
    await scrollToCenter(t, theme);
    expect(
      t.getSemantics(theme),
      isSemantics(
        label: '${l.themeLabel}\n${l.themeSystem}',
        isButton: true,
        hasTapAction: true,
      ),
    );
    await t.tap(theme);
    await settle(t);
    expect(
      t.getSemantics(find.byKey(const Key('theme-option-system'))),
      chosen(true),
    );
    expect(
      t.getSemantics(find.byKey(const Key('theme-option-dark'))),
      chosen(false),
    );
    handle.dispose();
  });

  testWidgets('streak and bell on Home can be opened with TalkBack', (t) async {
    final handle = t.ensureSemantics();
    await pumpApp(t, prefs: signedInPrefs, api: api());
    for (final label in [l.streakSemantics(3), l.notifications]) {
      expect(
        t.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(isButton: true, hasTapAction: true),
        reason: label,
      );
    }
    handle.dispose();
  });
}
