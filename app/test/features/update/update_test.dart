import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/core/external/external_actions.dart';
import 'package:dugsisare/features/update/app_updater.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/fake_external.dart';
import '../../helpers/fake_updater.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();

FakeApi api({Map<String, Object?> config = const {}}) => FakeApi()
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  ..on('GET', '/config', (_) => (200, {...configJson, ...config}))
  ..on('GET', '/quizzes/1', (_) => (200, quizJson));

const newVersion = PlayUpdate(
  versionCode: 5,
  canDownload: true,
  canUpdateNow: true,
);

Map<String, Object> askedBefore(Duration ago, {int code = 5}) => {
  ...signedInPrefs,
  'update_asked_code': code,
  'update_asked_at': fixedNow.subtract(ago).millisecondsSinceEpoch,
};

void main() {
  testWidgets('a new version: Google asks, then the student restarts', (
    t,
  ) async {
    final play = FakeUpdater(newVersion);
    await pumpApp(t, prefs: signedInPrefs, api: api(), updater: play);
    expect(play.asked, 1);
    expect(find.text(l.updateReady), findsNothing); // still downloading
    play.downloading.complete(true);
    await settle(t);
    expect(find.text(l.updateReady), findsOneWidget);
    await t.tap(find.text(l.updateRestart));
    expect(play.restarts, 1);
  });

  testWidgets('no new version, or not from Google Play: nothing shows', (
    t,
  ) async {
    final play = FakeUpdater();
    await pumpApp(t, prefs: signedInPrefs, api: api(), updater: play);
    expect(play.checks, 1);
    expect(play.asked, 0);
    expect(find.text(l.updateReady), findsNothing);
  });

  testWidgets('downloaded last time: offers the restart without asking', (
    t,
  ) async {
    final play = FakeUpdater(
      const PlayUpdate(versionCode: 5, downloaded: true),
    );
    await pumpApp(t, prefs: signedInPrefs, api: api(), updater: play);
    expect(play.asked, 0);
    expect(find.text(l.updateReady), findsOneWidget);
  });

  testWidgets('"No thanks" is remembered', (t) async {
    final play = FakeUpdater(newVersion);
    await pumpApp(t, prefs: signedInPrefs, api: api(), updater: play);
    play.downloading.complete(false);
    await settle(t);
    expect(find.text(l.updateReady), findsNothing);
    final p = await SharedPreferences.getInstance();
    expect(p.getInt('update_asked_code'), 5);
  });

  for (final (name, prefs, asked) in [
    ('not again the next day', askedBefore(const Duration(days: 1)), 0),
    ('again after a week', askedBefore(const Duration(days: 7)), 1),
    (
      'at once for a newer version',
      askedBefore(const Duration(days: 1), code: 4),
      1,
    ),
  ]) {
    testWidgets('asks $name', (t) async {
      final play = FakeUpdater(newVersion);
      await pumpApp(t, prefs: prefs, api: api(), updater: play);
      expect(play.asked, asked);
    });
  }

  testWidgets('never covers a quiz', (t) async {
    final play = FakeUpdater(newVersion);
    play.gate = true;
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(),
      updater: play,
    );
    c.read(routerProvider).push('/quiz/1');
    await settle(t);
    play.open();
    await settle(t);
    expect(play.asked, 0);
  });

  group('update required', () {
    Future<FakeExternal> tapUpdate(WidgetTester t, FakeUpdater play) async {
      final ext = FakeExternal();
      await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api(config: {'min_app_version': '1.2.0'}),
        updater: play,
        overrides: [externalActionsProvider.overrideWithValue(ext)],
      );
      await t.tap(find.text(l.updateButton));
      await settle(t);
      return ext;
    }

    testWidgets('updates inside the app when Google Play can', (t) async {
      final play = FakeUpdater(newVersion);
      final ext = await tapUpdate(t, play);
      expect(play.updatedNow, 1);
      expect(ext.opened, isEmpty);
    });

    testWidgets('opens the store page when that fails', (t) async {
      final play = FakeUpdater(newVersion)..nowResult = UpdateNowResult.failed;
      final ext = await tapUpdate(t, play);
      expect(ext.opened.single.toString(), contains('com.kulmis.dugsisare'));
    });
  });
}
