import 'dart:async';

import 'package:dugsisare/core/app_info.dart';
import 'package:dugsisare/core/content/models.dart';
import 'package:dugsisare/core/external/external_actions.dart';
import 'package:dugsisare/core/files/download_manager.dart';
import 'package:dugsisare/core/settings/theme_mode.dart';
import 'package:dugsisare/core/storage/prefs.dart';
import 'package:dugsisare/features/auth/auth_controller.dart';
import 'package:dugsisare/features/rating/rating_prompt.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/fake_external.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();

FakeApi api({Map<String, Object?> config = const {}}) => FakeApi()
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  ..on('GET', '/config', (_) => (200, {...configJson, ...config}));

void main() {
  group('version check', () {
    test('compares versions part by part', () {
      expect(isOlderVersion('1.0.0', '1.0.1'), isTrue);
      expect(isOlderVersion('1.9.0', '1.10.0'), isTrue);
      expect(isOlderVersion('1.2', '1.2.0'), isFalse);
      expect(isOlderVersion('2.0.0', '1.9.9'), isFalse);
      expect(isOlderVersion('1.0.0', '1.0.0'), isFalse);
      // Unknown versions never block the app.
      expect(isOlderVersion('', '9.0.0'), isFalse);
      expect(isOlderVersion('1.0.0', 'abc'), isFalse);
    });

    testWidgets('an old app must update and the button opens the store', (
      t,
    ) async {
      final ext = FakeExternal();
      await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api(config: {'min_app_version': '1.2.0'}),
        overrides: [externalActionsProvider.overrideWithValue(ext)],
      );
      expect(find.text(l.updateTitle), findsOneWidget);
      await t.tap(find.text(l.updateButton));
      await t.pump();
      expect(ext.opened.single.toString(), contains('com.kulmis.dugsisare'));
    });

    testWidgets('a current app opens normally', (t) async {
      await pumpApp(t, prefs: signedInPrefs, api: api());
      expect(find.text(l.updateTitle), findsNothing);
      expect(find.text('Mathematics'), findsOneWidget);
    });
  });

  testWidgets('maintenance shows a note on Home, downloads still listed', (
    t,
  ) async {
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api(config: {'maintenance': true}),
    );
    expect(find.text(l.maintenanceBody), findsOneWidget);
    expect(find.text('Mathematics'), findsOneWidget);
  });

  group('profile', () {
    Future<FakeExternal> openProfile(
      WidgetTester t, {
      Map<String, Object?> support = const {
        'whatsapp': '+252 61 000 0000',
        'email': 'help@example.com',
      },
      String location = '/help',
    }) async {
      final ext = FakeExternal();
      await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api(config: {'support': support}),
        location: location,
        overrides: [externalActionsProvider.overrideWithValue(ext)],
      );
      return ext;
    }

    testWidgets('shows the app version', (t) async {
      await openProfile(t, location: '/profile');
      await t.scrollUntilVisible(find.text(l.appVersion('1.0.0')), 200);
      expect(find.text(l.appVersion('1.0.0')), findsOneWidget);
    });

    testWidgets('support opens WhatsApp and email', (t) async {
      final ext = await openProfile(t);
      await scrollToCenter(t, find.text(l.supportWhatsapp));
      await t.tap(find.text(l.supportWhatsapp));
      await t.tap(find.text(l.supportEmail));
      await t.pump();
      expect(ext.opened.map((u) => u.toString()), [
        'https://wa.me/252610000000',
        'mailto:help@example.com?subject=Dugsi%20Sare',
      ]);
    });

    testWidgets('no support rows until the admin sets them', (t) async {
      await openProfile(t, support: const {'whatsapp': null, 'email': null});
      expect(find.text(l.supportWhatsapp), findsNothing);
      expect(find.text(l.supportEmail), findsNothing);
    });

    testWidgets('share sends the Play Store link', (t) async {
      final ext = await openProfile(t);
      await scrollToCenter(t, find.text(l.shareApp));
      await t.tap(find.text(l.shareApp));
      await t.pump();
      expect(ext.shared.single, contains('play.google.com'));
    });

    testWidgets('delete account asks first, then deletes and signs out', (
      t,
    ) async {
      final ext = FakeExternal();
      final fake = api()..on('DELETE', '/account', (_) => (204, null));
      final (_, c) = await pumpApp(
        t,
        prefs: {
          ...signedInPrefs,
          'notification_history:1': '{"notifications":[]}',
          'notifications_seen:1': 3,
        },
        api: fake,
        location: '/account',
        overrides: [externalActionsProvider.overrideWithValue(ext)],
      );
      await scrollToCenter(t, find.text(l.deleteAccount));
      await t.tap(find.text(l.deleteAccount));
      await settle(t);
      expect(find.text(l.deleteAccountBody), findsOneWidget);

      // Cancel first: nothing happens.
      await t.tap(find.text(l.cancel));
      await settle(t);
      expect(fake.requests.where((r) => r.method == 'DELETE'), isEmpty);

      await t.tap(find.text(l.deleteAccount));
      await settle(t);
      await t.tap(find.text(l.deleteAccountConfirm));
      await settle(t);
      expect(fake.requests.where((r) => r.method == 'DELETE'), hasLength(1));
      expect(c.read(authControllerProvider), isA<SignedOut>());
      expect(find.text(l.continueWithGoogle), findsOneWidget);
      final prefs = c.read(sharedPreferencesProvider);
      expect(prefs.getString('auth_user'), isNull);
      expect(prefs.getKeys().where((k) => k.contains('notification')), isEmpty);
    });

    testWidgets('delete account also stops files still on their way', (
      t,
    ) async {
      final fake = api()
        ..on('DELETE', '/account', (_) => (204, null))
        ..hold = ((o) =>
            o.path.startsWith('/files/') ? Completer<void>().future : null);
      final (_, c) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: fake,
        location: '/account',
      );
      ContentItem file(int id) => ContentItem(
        kind: ContentKind.exam,
        id: id,
        subjectId: 1,
        subjectName: 'Mathematics',
        title: 'Paper $id',
        isPremium: false,
        isNew: false,
        size: 10,
      );
      final dm = c.read(downloadManagerProvider.notifier);
      unawaited(dm.downloadAll([file(1), file(2)]));
      await settle(t);
      await scrollToCenter(t, find.text(l.deleteAccount));
      await t.tap(find.text(l.deleteAccount));
      await settle(t);
      await t.tap(find.text(l.deleteAccountConfirm));
      await settle(t);
      expect(
        c.read(downloadManagerProvider).values.map((s) => s.status),
        everyElement(DownloadStatus.none),
      );
    });

    testWidgets('signing out stops the files still waiting', (t) async {
      final gate = Completer<void>();
      final fake = api()
        ..on('POST', '/auth/logout', (_) => (200, <String, Object>{}))
        ..on('GET', '/files/exam/1', (_) => (200, [1, 2, 3]))
        ..on('GET', '/files/exam/2', (_) => (401, <String, Object>{}))
        ..hold = (o) => o.path == '/files/exam/1' ? gate.future : null;
      final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: fake);
      ContentItem file(int id) => ContentItem(
        kind: ContentKind.exam,
        id: id,
        subjectId: 1,
        subjectName: 'Mathematics',
        title: 'Paper $id',
        isPremium: false,
        isNew: false,
        size: 10,
      );
      final dm = c.read(downloadManagerProvider.notifier);
      unawaited(dm.downloadAll([file(1), file(2)]));
      await settle(t);
      await t.runAsync(c.read(authControllerProvider.notifier).signOut);
      gate.complete();
      await settle(t);
      expect(
        c.read(downloadManagerProvider).values.map((s) => s.status),
        everyElement(DownloadStatus.none),
      );
      expect(
        fake.requests.map((r) => r.path),
        isNot(contains('/files/exam/2')),
      );
    });

    testWidgets('delete account failing keeps the student signed in', (
      t,
    ) async {
      final fake = api()..on('DELETE', '/account', (_) => (500, {'code': 'x'}));
      final (_, c) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: fake,
        location: '/account',
      );
      await scrollToCenter(t, find.text(l.deleteAccount));
      await t.tap(find.text(l.deleteAccount));
      await settle(t);
      await t.tap(find.text(l.deleteAccountConfirm));
      await settle(t);
      expect(c.read(authControllerProvider), isA<SignedIn>());
      expect(find.text(l.deleteAccountFailed), findsOneWidget);
    });

    testWidgets('signing out on the Account page goes back to Profile', (
      t,
    ) async {
      await pumpApp(t, prefs: signedInPrefs, api: api(), location: '/profile');
      await scrollToCenter(t, find.byKey(const Key('account-row')));
      await t.tap(find.byKey(const Key('account-row')));
      await settle(t);
      await t.tap(find.text(l.signOut));
      await settle(t);
      expect(find.text(l.deleteAccount), findsNothing);
      expect(find.text(l.continueWithGoogle), findsOneWidget);
      expect(find.byKey(const Key('account-row')), findsNothing);
      expect(find.byKey(const Key('help-row')), findsOneWidget);
    });

    testWidgets('the card on top shows the student and opens Account', (
      t,
    ) async {
      await pumpApp(t, prefs: signedInPrefs, api: api(), location: '/profile');
      Finder inCard(String text) => find.descendant(
        of: find.byKey(const Key('student-card')),
        matching: find.text(text),
      );
      expect(inCard('Amina Hassan'), findsOneWidget);
      expect(inCard('amina@example.com'), findsOneWidget);
      expect(inCard(l.freePlan), findsOneWidget);
      await t.tap(inCard('Amina Hassan'));
      await settle(t);
      expect(find.text(l.deleteAccount), findsOneWidget);
    });

    testWidgets('a photo that cannot load leaves the initials', (t) async {
      await pumpApp(
        t,
        prefs: const {
          'onboarding_done': true,
          'auth_user': '{"id":1,"name":"Amina Hassan","email":"a@x.com","avatar_url":"https://x.test/a.png"}',
        },
        api: api(),
        location: '/profile',
      );
      expect(find.text('AH'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('signed out, the card has the Google button', (t) async {
      await pumpApp(
        t,
        prefs: const {'onboarding_done': true},
        api: api(),
        location: '/profile',
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('sign-in-card')),
          matching: find.text(l.continueWithGoogle),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('student-card')), findsNothing);
    });

    testWidgets('the theme row shows the theme and changes it', (t) async {
      final (_, c) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api(),
        location: '/profile',
      );
      final row = find.byKey(const Key('theme-row'));
      await scrollToCenter(t, row);
      expect(
        find.descendant(of: row, matching: find.text(l.themeSystem)),
        findsOneWidget,
      );
      await t.tap(row);
      await settle(t);
      await t.tap(find.byKey(const Key('theme-option-dark')));
      await settle(t);
      expect(c.read(themeModeProvider), ThemeMode.dark);
      expect(find.text(l.themeLight), findsNothing);
      expect(
        find.descendant(of: row, matching: find.text(l.themeDark)),
        findsOneWidget,
      );
    });
  });

  group('rating prompt', () {
    testWidgets('asks once, after the third finished quiz', (t) async {
      final ext = FakeExternal();
      final (_, c) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api(),
        overrides: [externalActionsProvider.overrideWithValue(ext)],
      );
      final rating = c.read(ratingPromptProvider);
      await rating.quizFinished();
      await rating.quizFinished();
      expect(ext.reviewRequests, 0);
      await rating.quizFinished();
      expect(ext.reviewRequests, 1);
      await rating.quizFinished();
      await rating.quizFinished();
      await rating.quizFinished();
      expect(ext.reviewRequests, 1);
    });
  });
}
