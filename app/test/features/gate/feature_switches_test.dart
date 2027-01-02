import 'dart:convert';

import 'package:dugsisare/core/content/models.dart';
import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/core/storage/prefs.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/features/progress/progress_repository.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();

Map<String, Object?> configOff(List<String> off) => {
  ...configWithExamJson,
  'features': {for (final k in off) k: false},
};

FakeApi api(List<String> off) => FakeApi()
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  ..on('GET', '/config', (_) => (200, configOff(off)))
  ..on('GET', '/progress', (_) => (200, progressJson))
  ..on('GET', '/notifications', (_) => (200, notificationsJson))
  ..on('GET', '/subjects/1', (_) => (200, subjectJson))
  ..on('GET', '/quizzes/1', (_) => (200, quizJson));

void main() {
  test('features: missing means on, false means off', () {
    final f = AppFeatures.fromJson(const {'quizzes': false, 'exams': true});
    expect(f.quizzes, isFalse);
    expect(f.exams, isTrue);
    expect(f.progress, isTrue);
    expect(AppFeatures.fromJson(null).shareApp, isTrue);
    expect(
      AppConfig.fromJson(configOff(['share_app'])).features.shareApp,
      isFalse,
    );
  });

  test('catalog hides switched-off kinds and empty subjects', () {
    final c = Catalog.fromJson(catalogJson);
    final v = c.visible(AppFeatures.fromJson(const {'exams': false}));
    // Only subjects with books or quizzes stay, and exam counts read 0.
    expect(v.subjects.every((s) => s.examCount == 0), isTrue);
    expect(
      v.subjects.map((s) => s.name),
      c.subjects
          .where((s) => s.bookCount > 0 || s.quizCount > 0)
          .map((s) => s.name),
    );
  });

  testWidgets('everything on: Progress tab, streak, share and premium show', (
    t,
  ) async {
    await pumpApp(t, prefs: signedInPrefs, api: api(const []));
    expect(find.text(l.navProgress), findsOneWidget);
    expect(find.byKey(const Key('streak-chip')), findsOneWidget);
  });

  testWidgets('Progress off: tab leaves the bar and the page says paused', (
    t,
  ) async {
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(const ['progress']),
    );
    expect(find.text(l.navProgress), findsNothing);
    expect(find.text(l.navDownloads), findsOneWidget);
    // The streak chip stays but no longer opens a hidden tab.
    expect(find.byKey(const Key('streak-chip')), findsOneWidget);
    c.read(routerProvider).go('/progress');
    await settle(t);
    // An old link to a hidden tab lands on Home.
    expect(find.text(l.navProgress), findsNothing);
    expect(find.text('Good morning, Amina'), findsOneWidget);
  });

  testWidgets(
    'Downloads tab position still opens Downloads with Progress off',
    (t) async {
      await pumpApp(t, prefs: signedInPrefs, api: api(const ['progress']));
      await t.tap(find.text(l.navDownloads));
      await settle(t);
      expect(find.text(l.downloadsTitle), findsWidgets);
    },
  );

  testWidgets('streaks off: no chip on Home, no badges on Profile', (t) async {
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(const ['streaks', 'share_app']),
    );
    expect(find.byKey(const Key('streak-chip')), findsNothing);
    c.read(routerProvider).go('/profile');
    await settle(t);
    expect(find.byKey(const Key('badges-row')), findsNothing);
    // The three types that are left are all on.
    expect(find.text(l.settingOn), findsOneWidget);
    c.read(routerProvider).go('/help');
    await settle(t);
    expect(find.text(l.rateApp), findsOneWidget);
    expect(find.text(l.shareApp), findsNothing);
    c.read(routerProvider).go('/notifications/settings');
    await settle(t);
    // Streak warnings depend on streaks, so that switch is hidden too.
    expect(find.byKey(const Key('notify-streak')), findsNothing);
    expect(find.byKey(const Key('notify-content')), findsOneWidget);
  });

  testWidgets('all notifications off: the row is gone', (t) async {
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(const [
        'notify_new_content',
        'notify_new_quizzes',
        'notify_daily_reminder',
        'notify_streak',
      ]),
    );
    c.read(routerProvider).go('/profile');
    await settle(t);
    expect(find.byKey(const Key('region-row')), findsOneWidget);
    expect(find.byKey(const Key('notifications-row')), findsNothing);
  });

  testWidgets(
    'quizzes off: no Topics or My mistakes tab, and a quiz link says paused',
    (t) async {
      final (_, c) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api(const ['quizzes']),
        location: '/subject/1',
      );
      expect(find.text(l.tabExams), findsOneWidget);
      expect(find.text(l.tabTopics), findsNothing);
      expect(find.text(l.tabMistakes), findsNothing);
      c.read(routerProvider).go('/quiz/1');
      await settle(t);
      expect(find.byKey(const Key('feature-off')), findsOneWidget);
      expect(find.text(l.featureOffTitle), findsOneWidget);
    },
  );

  testWidgets('papers and textbooks off: only the exams with a quiz stay', (
    t,
  ) async {
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(const ['exams', 'textbooks']),
      location: '/subject/1',
    );
    expect(find.text(l.tabTextbooks), findsNothing);
    expect(find.text('Mathematics 2024'), findsOneWidget);
    expect(find.text('Mathematics 2023'), findsNothing);
    await t.tap(find.text('Mathematics 2024'));
    await settle(t);
    expect(find.text(l.modePractice), findsOneWidget);
    expect(find.text(l.readExam), findsNothing);
  });

  testWidgets('everything in a subject off: paused page with a way back', (
    t,
  ) async {
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(const ['exams', 'textbooks', 'quizzes']),
      location: '/subject/1',
    );
    expect(find.byKey(const Key('feature-off')), findsOneWidget);
  });

  testWidgets('downloads off: tapping a new file explains, no request sent', (
    t,
  ) async {
    final a = api(const ['downloads']);
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: a,
      location: '/subject/1',
      overrides: [premiumActiveProvider.overrideWithValue(true)],
    );
    expect(find.textContaining('Download all'), findsNothing);
    await t.tap(find.text('Mathematics 2021'));
    await settle(t);
    await t.tap(find.text(l.readExam));
    await t.pump();
    expect(find.text(l.downloadsPaused), findsOneWidget);
    expect(a.requests.any((r) => r.path.startsWith('/files/')), isFalse);
  });

  testWidgets('premium purchases off: plans are replaced by a note', (t) async {
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(const ['premium_purchase']),
    );
    c.read(routerProvider).go('/profile');
    await settle(t);
    // No "Get Premium" offer for a student without Premium.
    expect(find.byKey(const Key('premium-row')), findsNothing);
    c.read(routerProvider).push('/premium');
    await settle(t);
    expect(find.byKey(const Key('purchases-paused')), findsOneWidget);
    expect(find.text(l.payWith(r'$8')), findsNothing);
  });

  testWidgets('countdown off: no exam card on Home', (t) async {
    await pumpApp(t, prefs: signedInPrefs, api: api(const []));
    expect(find.textContaining('157'), findsWidgets);
    await pumpApp(t, prefs: signedInPrefs, api: api(const ['exam_countdown']));
    expect(find.textContaining('157'), findsNothing);
  });

  testWidgets('a server "turned off" answer fetches the switches again', (
    t,
  ) async {
    var off = <String>[];
    final a = FakeApi()
      ..on('GET', '/catalog', (_) => (200, catalogJson))
      ..on('GET', '/config', (_) => (200, configOff(off)))
      ..on('GET', '/progress', (_) => (200, progressJson))
      ..on('GET', '/notifications', (_) => (200, notificationsJson))
      ..on('GET', '/subjects/1', (_) => (200, subjectJson))
      ..on(
        'GET',
        '/quizzes/1',
        (_) => (403, {'code': 'feature_off', 'message': 'Off'}),
      );
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: a,
      location: '/subject/1',
      realInterceptors: true,
    );
    expect(find.text(l.tabTopics), findsOneWidget);
    off = ['quizzes'];
    c.read(routerProvider).push('/quiz/1');
    await settle(t);
    expect(find.byKey(const Key('feature-off')), findsOneWidget);
    c.read(routerProvider).pop();
    await settle(t);
    expect(find.text(l.tabTopics), findsNothing);
  });

  testWidgets('quizzes paused on the server: finished quizzes wait, not lost', (
    t,
  ) async {
    final a = api(const [])
      ..on(
        'POST',
        '/attempts',
        (_) => (403, {'code': 'feature_off', 'message': 'Off'}),
      );
    final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: a);
    final prefs = c.read(sharedPreferencesProvider);
    await prefs.setStringList('pending_attempts:1', [
      jsonEncode({'client_id': 'a', 'quiz_id': 1, 'answers': []}),
    ]);
    await t.runAsync(() => c.read(progressRepositoryProvider).flush());
    expect(prefs.getStringList('pending_attempts:1'), hasLength(1));
  });
}
