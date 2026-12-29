import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/core/content/content_repository.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

final l = AppLocalizationsEn();

void main() {
  FilledButton button(WidgetTester t) => t.widget(find.byType(FilledButton));

  testWidgets('first open: 3 welcome screens, grade, region, then Home', (
    t,
  ) async {
    final fake = FakeApi()..on('GET', '/catalog', (_) => (200, fiveGradesJson));
    await pumpApp(t, api: fake);
    for (final title in [l.welcome1Title, l.welcome2Title, l.welcome3Title]) {
      expect(find.text(title), findsOneWidget);
      await t.tap(find.text(l.next));
      await t.pumpAndSettle();
    }
    expect(find.text(l.gradeQuestion), findsOneWidget);
    expect(find.text(l.skip), findsNothing);
    expect(button(t).onPressed, isNull);
    // A swipe does not pass the question.
    await t.drag(find.byType(PageView), const Offset(-350, 0));
    await t.pumpAndSettle();
    expect(find.text(l.gradeQuestion), findsOneWidget);
    await t.tap(find.text('Grade 8'));
    await t.pumpAndSettle();
    await t.tap(find.text(l.next));
    await t.pumpAndSettle();

    expect(find.text(l.regionQuestion), findsOneWidget);
    expect(button(t).onPressed, isNull);
    await scrollListTo(t, 'welcome-regions', find.text('Mudug'));
    await t.tap(find.text('Mudug'));
    await t.pumpAndSettle();
    await t.tap(find.text(l.getStarted));
    await settle(t);

    expect(find.text(l.navHome), findsWidgets);
    expect(find.text('Science'), findsOneWidget); // Grade 8
    expect(find.text(l.gradeQuestion), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('grade_id'), 2);
    expect(prefs.getString('region'), 'mudug');
    // Signed out: nothing leaves the phone.
    expect(fake.requests.where((r) => r.method == 'PUT'), isEmpty);
  });

  testWidgets('Skip goes to the questions, and works without internet', (
    t,
  ) async {
    await pumpApp(t);
    await t.tap(find.text(l.skip));
    await settle(t, rounds: 20);
    expect(find.text(l.gradeQuestion), findsOneWidget);
    await t.tap(find.text(l.next));
    await settle(t);
    expect(find.text(l.regionQuestion), findsOneWidget);
    await t.tap(find.text('Awdal'));
    await t.pump();
    await t.tap(find.text(l.getStarted));
    await settle(t);
    expect(find.text(l.navHome), findsWidgets);
  });

  testWidgets('first open with no grade to show yet: not stuck, and it does '
      'not blame the internet', (t) async {
    final fake = FakeApi()..on('GET', '/catalog', (_) => (200, onlyGrades({})));
    await pumpApp(t, api: fake);
    await t.tap(find.text(l.skip));
    await settle(t);
    expect(find.text(l.welcomeGradesSoon), findsOneWidget);
    expect(find.text(l.welcomeGradesOffline), findsNothing);
    await t.tap(find.text(l.next));
    await settle(t);
    await t.tap(find.text('Awdal'));
    await t.pump();
    await t.tap(find.text(l.getStarted));
    await settle(t);
    expect(find.text(l.nothingYet), findsOneWidget);
    expect(find.text(l.gradeQuestion), findsNothing);
  });

  testWidgets('first open with one grade: can go on without it, and Home asks '
      'when there are more', (t) async {
    var orders = {12};
    final fake = FakeApi()
      ..on('GET', '/catalog', (_) => (200, onlyGrades(orders)));
    final (_, c) = await pumpApp(t, api: fake);
    await t.tap(find.text(l.skip));
    await settle(t);
    expect(find.text('Grade 12'), findsOneWidget);
    expect(find.text(l.welcomeGradeMissing), findsOneWidget);
    await t.tap(find.text(l.next));
    await settle(t);
    await t.tap(find.text('Awdal'));
    await t.pump();
    await t.tap(find.text(l.getStarted));
    await settle(t);
    expect(find.text('Mathematics'), findsOneWidget);
    expect(find.text(l.gradeQuestion), findsNothing);

    orders = {8, 12};
    await t.runAsync(() => c.read(catalogProvider.notifier).reload());
    await settle(t);
    expect(find.text(l.gradeQuestion), findsOneWidget);
  });

  testWidgets('welcome screens are skipped after the first open', (t) async {
    await pumpApp(t, prefs: {'onboarding_done': true});
    expect(find.text(l.welcome1Title), findsNothing);
    expect(find.text(l.navHome), findsWidgets);
  });

  testWidgets('a student can browse tabs before signing in', (t) async {
    await pumpApp(t, prefs: {'onboarding_done': true});
    await t.tap(find.text(l.navDownloads));
    await t.pumpAndSettle();
    expect(find.text(l.nothingSaved), findsOneWidget);
    await t.tap(find.text(l.navProfile));
    await t.pumpAndSettle();
    expect(find.text(l.continueWithGoogle), findsOneWidget);
  });

  testWidgets('the bottom bar has four tabs', (t) async {
    await pumpApp(t, prefs: {'onboarding_done': true});
    final bar = t.widget<NavigationBar>(find.byType(NavigationBar));
    expect(
      [for (final d in bar.destinations) (d as NavigationDestination).label],
      [l.navHome, l.navProgress, l.navDownloads, l.navProfile],
    );
  });

  testWidgets('"Browse subjects" in empty Downloads opens Home', (t) async {
    final (_, c) = await pumpApp(
      t,
      prefs: {'onboarding_done': true},
      location: '/downloads',
    );
    await t.tap(find.text(l.browseSubjects));
    await settle(t);
    final bar = t.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.selectedIndex, 0);
    expect(c.read(routerProvider).state.uri.path, '/home');
  });
}
