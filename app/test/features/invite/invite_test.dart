import 'dart:convert';

import 'package:dugsisare/core/external/external_actions.dart';
import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/invite/invite_links.dart';
import 'package:dugsisare/features/invite/invites.dart';
import 'package:dugsisare/features/notifications/push_bridge.dart';
import 'package:dugsisare/features/onboarding/welcome_screen.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/fake_external.dart';
import '../../helpers/fake_invite.dart';
import '../../helpers/premium_signer.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();
const link = 'https://site.test/i/k7m2pqr';
const ready = <String, Object>{'onboarding_done': true};

void main() {
  late PremiumSigner signer;
  late Map<String, Object?> premium;
  setUpAll(() async {
    signer = await PremiumSigner.create();
    premium = await signer.sign(until: '2026-12-17T09:00:00Z');
  });

  /// The server: [answer] is what it says about the link.
  FakeApi server({
    Map<String, Object?>? config,
    Map<String, Object?>? status,
    (int, Object?) Function()? answer,
  }) => FakeApi()
    ..on('GET', '/catalog', (_) => (200, catalogJson))
    ..on('GET', '/config', (_) => (200, config ?? inviteConfig()))
    ..on('GET', '/premium', (_) => (200, premium))
    ..on('GET', '/invite', (_) => (200, status ?? inviteStatus()))
    ..on(
      'POST',
      '/auth/google',
      (_) => (
        200,
        {
          'token': 't',
          'user': {'id': 1, 'name': 'Amina Hassan', 'email': 'a@example.com'},
        },
      ),
    )
    ..on(
      'POST',
      '/invite/claim',
      (_) =>
          answer?.call() ??
          (200, {'status': 'rewarded', 'friend_days': 3, 'inviter_days': 3}),
    );

  Future<(FakeApi, dynamic, FakeExternal)> open(
    WidgetTester t, {
    Map<String, Object> prefs = ready,
    FakeInviteLinks? links,
    FakeApi? api,
    String? location,
    DateTime? now,
  }) async {
    final ext = FakeExternal();
    final (fake, c) = await pumpApp(
      t,
      prefs: prefs,
      api: api ?? server(),
      location: location,
      now: now,
      overrides: [
        inviteLinksProvider.overrideWithValue(links ?? FakeInviteLinks()),
        externalActionsProvider.overrideWithValue(ext),
        premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
      ],
    );
    return (fake, c, ext);
  }

  Iterable<dynamic> claims(FakeApi api) =>
      api.requests.where((r) => r.path == '/invite/claim').map((r) => r.data);

  Future<void> signIn(WidgetTester t) async {
    await t.tap(find.text(l.continueWithGoogle));
    await settle(t);
  }

  test('a link says which friend and which exam', () {
    (String?, int?, int?)? read(String? s) {
      final a = AppLink.parse(s);
      return a == null ? null : (a.code, a.subjectId, a.examId);
    }

    expect(read(link), ('k7m2pqr', null, null));
    expect(read('dugsisare://open/i/K7M2PQR'), ('k7m2pqr', null, null));
    expect(read('https://site.test/app/e/3/41/k7m2pqr'), ('k7m2pqr', 3, 41));
    expect(read('dugsisare://open/e/3/41'), (null, 3, 41));
    expect(read('invite=k7m2pqr'), ('k7m2pqr', null, null));
    expect(read('exam=3-41&invite=k7m2pqr'), ('k7m2pqr', 3, 41));
    for (final other in [
      null,
      '',
      'utm_source=google-play&utm_medium=organic',
      'https://site.test/',
      'https://site.test/i/',
      'https://site.test/i/../../x',
      'dugsisare://open/e/3',
      'dugsisare://open/e/a/b',
      'exam=3',
      '%%%',
    ]) {
      expect(read(other), null, reason: '$other');
    }
  });

  testWidgets('a friend from Google Play signs in and gets the free days', (
    t,
  ) async {
    final (api, c, _) = await open(
      t,
      prefs: const {},
      links: FakeInviteLinks(note: 'invite=k7m2pqr'),
    );
    // Before the welcome pages.
    expect(find.text(l.invitedTitle), findsOneWidget);
    expect(find.text(l.invitedBodySame(3)), findsOneWidget);
    await signIn(t);

    final sent = claims(api).single as Map;
    expect(sent['code'], 'k7m2pqr');
    expect(sent['source'], 'play');
    expect(sent['phone'], matches(RegExp(r'^[a-f0-9]{64}$')));
    expect('$sent', isNot(contains('a1b2c3')));
    expect(find.text(l.inviteRewardTitle(3)), findsOneWidget);
    expect(find.textContaining('17 Dec 2026'), findsOneWidget);
    expect(find.textContaining(l.inviteRewardFriend(3)), findsOneWidget);
    expect(c.read(premiumActiveProvider), true);

    await t.tap(find.text(l.inviteMyFriends));
    await settle(t);
    expect(find.text(l.inviteHeroSame(3)), findsOneWidget);
    c.read(routerProvider).pop();
    await settle(t);
    await t.tap(find.text(l.inviteStart));
    await settle(t);
    expect(c.read(routerProvider).state.matchedLocation, '/welcome');
  });

  testWidgets('not now: the days still come when they sign in later', (
    t,
  ) async {
    final (api, c, _) = await open(t, links: FakeInviteLinks(first: link));
    await t.tap(find.text(l.notNow));
    await settle(t);
    expect(find.text(l.invitedTitle), findsNothing);
    c.read(routerProvider).go('/profile');
    await settle(t);
    await signIn(t);
    expect(claims(api), hasLength(1));
    expect(find.text(l.inviteRewardTitle(3)), findsOneWidget);
    await t.tap(find.text(l.inviteStart));
    await settle(t);
    expect(c.read(routerProvider).state.matchedLocation, '/profile');
  });

  testWidgets('a student who is signed in hears why a link gives nothing', (
    t,
  ) async {
    var status = 'old_student';
    final links = FakeInviteLinks();
    final (_, c, _) = await open(
      t,
      prefs: signedInPrefs,
      links: links,
      api: server(answer: () => (200, {'status': status})),
    );
    for (final (s, title, body) in [
      ('old_student', l.inviteOldTitle, l.inviteOldBody),
      ('same_phone', l.inviteOldTitle, l.inviteSamePhoneBody),
      ('own', l.inviteOwnTitle, l.inviteOwnBody),
    ]) {
      status = s;
      links.onLink!(link);
      await settle(t);
      expect(find.text(title), findsOneWidget, reason: s);
      expect(find.text(body), findsOneWidget);
      await t.tap(find.text(l.done));
      await settle(t);
      expect(c.read(routerProvider).state.matchedLocation, '/home');
    }
    status = 'unknown';
    links.onLink!(link);
    await settle(t);
    expect(c.read(routerProvider).state.matchedLocation, '/home');
  });

  testWidgets('no internet: asked again when the app opens', (t) async {
    final (api, c, _) = await open(
      t,
      prefs: signedInPrefs,
      links: FakeInviteLinks(first: link),
      api: server(answer: () => (500, {})),
    );
    expect(claims(api), hasLength(1));
    expect(find.text(l.inviteRewardTitle(3)), findsNothing);
    api.on(
      'POST',
      '/invite/claim',
      (_) => (200, {'status': 'rewarded', 'friend_days': 3, 'inviter_days': 0}),
    );
    await t.runAsync(() async => c.read(invitesProvider).act());
    await settle(t);
    expect(find.text(l.inviteRewardTitle(3)), findsOneWidget);
    // The friend has all their days: nothing is said about them.
    expect(find.textContaining('Your friend got'), findsNothing);
    await t.runAsync(() async => c.read(invitesProvider).act());
    expect(claims(api), hasLength(2));
  });

  testWidgets('an old link is forgotten after 7 days', (t) async {
    final (api, _, _) = await open(
      t,
      prefs: {
        ...signedInPrefs,
        'invite_code': jsonEncode({
          'code': 'k7m2pqr',
          'at': fixedNow
              .subtract(const Duration(days: 8))
              .millisecondsSinceEpoch,
        }),
      },
    );
    expect(claims(api), isEmpty);
  });

  testWidgets('an exam link opens the exam, and the invite waits quietly', (
    t,
  ) async {
    final (api, c, _) = await open(
      t,
      prefs: const {},
      links: FakeInviteLinks(note: 'exam=3-41&invite=k7m2pqr'),
    );
    expect(c.read(routerProvider).state.matchedLocation, '/welcome');
    t.widget<WelcomeScreen>(find.byType(WelcomeScreen)).onDone();
    await settle(t);
    expect(c.read(routerProvider).state.matchedLocation, '/subject/3/exam/41');
    expect(claims(api), isEmpty);
    expect(find.text(l.invitedTitle), findsNothing);
  });

  testWidgets('switched off: nothing of it shows, and links do nothing', (
    t,
  ) async {
    final (api, c, _) = await open(
      t,
      prefs: signedInPrefs,
      links: FakeInviteLinks(first: link),
      api: server(config: configJson),
    );
    expect(find.byKey(const Key('invite-card')), findsNothing);
    expect(claims(api), isEmpty);
    c.read(routerProvider).go('/profile');
    await settle(t);
    expect(find.byKey(const Key('invite-row')), findsNothing);
    c.read(routerProvider).go('/invite');
    await settle(t);
    expect(find.byKey(const Key('feature-off')), findsOneWidget);
  });

  testWidgets('the page shares and copies the link, and shows the numbers', (
    t,
  ) async {
    final copied = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final (api, _, ext) = await open(
      t,
      prefs: signedInPrefs,
      location: '/profile',
    );
    await t.tap(find.byKey(const Key('invite-row')));
    await settle(t);
    expect(find.text('6 of 30'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(
      api.requests.lastWhere((r) => r.path == '/invite').headers['X-Phone'],
      matches(RegExp(r'^[a-f0-9]{64}$')),
    );
    await t.tap(find.text(l.inviteShare));
    expect(ext.shared, ['Open my link: $link']);
    await t.tap(find.text(l.inviteCopy));
    await settle(t, rounds: 2);
    expect(copied, [link]);
    await t.tap(find.text(l.inviteHow));
    await settle(t);
    expect(find.text(l.inviteHow3Body(3, 3)), findsOneWidget);
    expect(find.text(l.inviteRulesMax(30)), findsOneWidget);
  });

  testWidgets('the card on Home goes away for good', (t) async {
    final (_, c, _) = await open(t, prefs: signedInPrefs);
    expect(find.text(l.inviteCardSame(3)), findsOneWidget);
    await t.tap(find.byKey(const Key('invite-card-close')));
    await settle(t);
    expect(find.byKey(const Key('invite-card')), findsNothing);
    c.read(routerProvider).go('/profile');
    await settle(t);
    c.read(routerProvider).go('/home');
    await settle(t);
    expect(find.byKey(const Key('invite-card')), findsNothing);
  });

  testWidgets('pictures go out with the link, also one of the result', (
    t,
  ) async {
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    );
    const url = 'https://site.test/invite-picture/study.png';
    final api = server(status: inviteStatus(pictures: [url]))
      ..on('GET', url, (_) => (200, png));
    final (_, c, ext) = await open(t, prefs: signedInPrefs, api: api);
    c
        .read(routerProvider)
        .push(
          '/invite/pictures',
          extra: (correct: 48, total: 55, exam: 'Biology 2025'),
        );
    await settle(t);
    await t.tap(find.bySemanticsLabel(l.inviteSharePicture).last);
    await settle(t, rounds: 2);
    expect(ext.pictures.single.$1, png);
    expect(ext.pictures.single.$2, 'Open my link: $link');
    expect(find.text('48 of 55'), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('score-picture')));
      await Future<void>.delayed(const Duration(milliseconds: 800));
    });
    await settle(t);
    final size = await t.runAsync(
      () async => decodeImageFromList(ext.pictures.last.$1),
    );
    expect((size!.width, size.height), (1080, 1920));
  });

  testWidgets('with questions to answer, the days come after the last one', (
    t,
  ) async {
    final api = server(
      config: inviteConfig(questions: 2),
      answer: () => (200, {'status': 'waiting'}),
    )..on('POST', '/invite/answers', (_) => (200, inviteStatus(questions: 2)));
    final (_, c, _) = await open(
      t,
      prefs: signedInPrefs,
      links: FakeInviteLinks(first: link),
      api: api,
    );
    expect(find.text(l.inviteWaitingCount(0, 2)), findsOneWidget);
    final answers = c.read(inviteAnswersProvider.notifier);
    await answers.answered(11);
    await answers.answered(11);
    await settle(t);
    expect(find.text(l.inviteWaitingCount(1, 2)), findsOneWidget);
    expect(api.requests.where((r) => r.path == '/invite/answers'), isEmpty);
    await t.runAsync(() => answers.answered(12));
    await settle(t, rounds: 2);
    expect(
      (api.requests.lastWhere((r) => r.path == '/invite/answers').data
          as Map)['question_ids'],
      [11, 12],
    );
    expect(find.text(l.inviteRewardTitle(3)), findsOneWidget);
    expect(find.byKey(const Key('invite-waiting')), findsNothing);
    expect(c.read(premiumActiveProvider), true);
  });

  testWidgets('the APK asks a new student once to tap the link again', (
    t,
  ) async {
    final links = FakeInviteLinks(play: false);
    final (api, _, _) = await open(
      t,
      location: '/profile',
      links: links,
      api: server(status: inviteStatus(canClaim: true)),
    );
    await signIn(t);
    expect(find.text(l.inviteWhoTitle), findsOneWidget);
    links.onLink!('dugsisare://open/i/k7m2pqr');
    await settle(t);
    expect((claims(api).single as Map)['source'], 'apk');
    expect(find.text(l.inviteRewardTitle(3)), findsOneWidget);
  });

  testWidgets('an exam is shared with the invite in its link', (t) async {
    final (api, c, ext) = await open(
      t,
      prefs: signedInPrefs,
      api: server()..on('GET', '/subjects/1', (_) => (200, subjectJson)),
    );
    c.read(routerProvider).push('/subject/1/exam/11');
    await settle(t);
    await t.tap(find.bySemanticsLabel(l.shareExam));
    await settle(t);
    expect(ext.shared.single, endsWith('/e/1/11/k7m2pqr'));
    // Without an answer it still goes out.
    api.on('GET', '/invite', (_) => (500, {}));
    await t.tap(find.bySemanticsLabel(l.shareExam));
    await settle(t);
    expect(ext.shared.last, endsWith('/e/1/11'));
  });

  test('the message about a friend opens Invite friends', () {
    expect(pushRoute(const {'type': 'invite'}), '/invite');
  });
}
