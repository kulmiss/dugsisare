import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dugsisare/features/premium/payments.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/premium_signer.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();

void main() {
  test('wallet numbers are read the same way the server reads them', () {
    for (final input in [
      '61 234 5678',
      '0612345678',
      '+252 61 234 5678',
      '252612345678',
      '00252 61 234 5678',
      '+252 061 234 5678', // typed after the "+252" on screen, zero included
    ]) {
      expect(normalizeWalletNumber(input), '612345678', reason: input);
    }
    expect(normalizeWalletNumber('12345'), isNull);
    expect(normalizeWalletNumber('51 234 5678'), isNull);
  });

  late PremiumSigner signer;
  setUpAll(() async => signer = await PremiumSigner.create());

  FakeApi api() => FakeApi()
    ..on('GET', '/config', (_) => (200, configJson))
    ..on('GET', '/catalog', (_) => (200, catalogJson));

  Future<FakeApi> open(
    WidgetTester t, {
    FakeApi? fake,
    Map<String, Object> prefs = signedInPrefs,
  }) async {
    final (a, _) = await pumpApp(
      t,
      prefs: prefs,
      api: fake ?? api(),
      location: '/premium',
      overrides: [
        premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
      ],
    );
    return a;
  }

  testWidgets('a pasted 00252 number fits in the box and is sent right', (
    t,
  ) async {
    Object? sent;
    final fake = api()
      ..on('POST', '/payments', (o) {
        sent = o.data;
        return (402, {'payment': payment(status: 'failed'), 'message': 'no'});
      });
    await open(t, fake: fake);
    await t.enterText(
      find.byKey(const Key('wallet-number')),
      '00252 61 234 5678',
    );
    await t.tap(find.text(l.payWith(r'$8')));
    await settle(t);
    expect((sent as Map?)?['phone'], '612345678');
  });

  testWidgets('Premium given by the admin is shown as a gift', (t) async {
    final gift = payment(plan: 'manual', status: 'manual')
      ..['phone'] = null
      ..['amount'] = '0.00';
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api()
        ..on(
          'GET',
          '/payments',
          (_) => (
            200,
            {
              'payments': [gift],
            },
          ),
        ),
      location: '/payments',
    );
    expect(find.textContaining(l.planGift.toLowerCase()), findsOneWidget);
    expect(find.textContaining(l.planMonthly.toLowerCase()), findsNothing);
  });

  testWidgets('shows both plans with prices from the server', (t) async {
    await open(t);
    expect(find.text(l.planYearly), findsOneWidget);
    expect(find.text(l.planMonthly), findsOneWidget);
    expect(find.text(r'$8'), findsOneWidget);
    expect(find.text(r'$1'), findsOneWidget);
    expect(find.text(l.planSave(33)), findsOneWidget);
    expect(find.text(l.payWith(r'$8')), findsOneWidget);
  });

  testWidgets('a wrong wallet number is caught before paying', (t) async {
    final a = await open(t);
    await t.enterText(find.byKey(const Key('wallet-number')), '12345');
    await t.tap(find.text(l.payWith(r'$8')));
    await settle(t);
    expect(find.text(l.walletNumberInvalid), findsOneWidget);
    expect(a.requests.where((r) => r.path == '/payments'), isEmpty);
  });

  testWidgets('a number typed on an Arabic keyboard works', (t) async {
    await open(t);
    final field = find.byKey(const Key('wallet-number'));
    await t.enterText(field, '٦١ ٢٣٤ ٥٦٧٨');
    expect(t.widget<TextField>(field).controller!.text, '61 234 5678');
    await t.enterText(field, '۶۱۲۳۴۵۶۷۸'); // the Persian and Urdu shapes
    expect(find.text('612345678'), findsOneWidget);
  });

  testWidgets('paying monthly sends the plan and number, then Premium is on', (
    t,
  ) async {
    final fake = api();
    final signed = await signer.sign(until: '2027-01-14T09:00:00Z');
    Object? sent;
    fake.on('POST', '/payments', (o) {
      sent = o.data;
      return (
        200,
        {
          'payment': payment(plan: 'monthly'),
          'premium': {'active': true, ...signed},
        },
      );
    });
    await open(t, fake: fake);

    await t.tap(find.text(l.planMonthly));
    await t.pump();
    await t.enterText(find.byKey(const Key('wallet-number')), '61 234 5678');
    await t.tap(find.text(l.payWith(r'$1')));
    await settle(t);

    expect(sent, {
      'plan': 'monthly',
      'phone': '612345678',
      'shown_price': '1.00',
    });
    expect(find.text(l.paySuccessTitle), findsOneWidget);
    expect(find.text(l.premiumEnds('14 Jan 2027')), findsOneWidget);
  });

  testWidgets(
    'a declined payment shows the reason and lets the student retry',
    (t) async {
      final fake = api()
        ..on(
          'POST',
          '/payments',
          (_) => (
            402,
            {
              'code': 'payment_failed',
              'message': 'Not enough balance.',
              'payment': payment(status: 'failed'),
            },
          ),
        );
      await open(t, fake: fake);
      await t.enterText(find.byKey(const Key('wallet-number')), '612345678');
      await t.tap(find.text(l.payWith(r'$8')));
      await settle(t);
      expect(find.text('Not enough balance.'), findsOneWidget);
      expect(find.text(l.payWith(r'$8')), findsOneWidget);
    },
  );

  testWidgets('a payment already waiting is explained, not a generic error', (
    t,
  ) async {
    final fake = api()
      ..on(
        'POST',
        '/payments',
        (_) => (409, {'code': 'payment_in_progress', 'message': 'Waiting'}),
      );
    await open(t, fake: fake);
    await t.enterText(find.byKey(const Key('wallet-number')), '612345678');
    await t.tap(find.text(l.payWith(r'$8')));
    await settle(t);
    expect(find.text(l.paymentInProgress), findsOneWidget);
  });

  testWidgets('Premium that already runs to the last date is explained', (
    t,
  ) async {
    final fake = api()
      ..on(
        'POST',
        '/payments',
        (_) => (422, {'code': 'premium_full', 'message': 'Enough'}),
      );
    await open(t, fake: fake);
    await t.enterText(find.byKey(const Key('wallet-number')), '612345678');
    await t.tap(find.text(l.payWith(r'$8')));
    await settle(t);
    expect(find.text(l.premiumFull), findsOneWidget);
  });

  testWidgets('a price changed meanwhile is shown before anything is paid', (
    t,
  ) async {
    var yearly = '8.00';
    final fake = api()
      ..on(
        'GET',
        '/config',
        (_) => (
          200,
          {
            ...configJson,
            'prices': {'monthly': '1.00', 'yearly': yearly},
          },
        ),
      )
      ..on(
        'POST',
        '/payments',
        (_) => (409, {'code': 'price_changed', 'message': 'New price'}),
      );
    await open(t, fake: fake);
    await t.enterText(find.byKey(const Key('wallet-number')), '612345678');
    yearly = '10.00'; // the admin changes it while the page is open
    await t.tap(find.text(l.payWith(r'$8')));
    await settle(t);
    final sent = fake.requests.lastWhere((r) => r.path == '/payments');
    expect((sent.data as Map)['shown_price'], '8.00');
    expect(find.text(l.priceChanged), findsOneWidget);
    expect(find.text(l.payWith(r'$10')), findsOneWidget);
  });

  testWidgets('a slow payment waits, then "Check again" finds it approved', (
    t,
  ) async {
    final fake = api()
      ..on(
        'POST',
        '/payments',
        (_) => (
          202,
          {'code': 'payment_pending', 'payment': payment(status: 'pending')},
        ),
      );
    await open(t, fake: fake);
    await t.enterText(find.byKey(const Key('wallet-number')), '612345678');
    await t.tap(find.text(l.payWith(r'$8')));
    await settle(t);
    expect(find.text(l.payPendingTitle), findsOneWidget);

    final signed = await signer.sign();
    fake
      ..on('GET', '/payments/7', (_) => (200, {'payment': payment()}))
      ..on('GET', '/premium', (_) => (200, signed));
    await t.tap(find.text(l.checkAgain));
    await settle(t);
    expect(find.text(l.paySuccessTitle), findsOneWidget);
  });

  testWidgets(
    'renewing early: when the answer is lost, "Check again" waits for the new end date',
    (t) async {
      // Premium until 14 Jan 2027 already; the student pays for a month more and the
      // phone gives up waiting before the server answers.
      final before = await signer.sign(until: '2027-01-14T09:00:00Z');
      final fake = api()
        ..on('GET', '/premium', (_) => (200, before))
        ..on(
          'POST',
          '/payments',
          (o) => throw DioException.receiveTimeout(
            timeout: const Duration(minutes: 3),
            requestOptions: o,
          ),
        );
      await open(t, fake: fake);
      await t.enterText(find.byKey(const Key('wallet-number')), '612345678');
      await t.tap(find.text(l.payWith(r'$8')));
      await settle(t);
      expect(find.text(l.payPendingTitle), findsOneWidget);

      // Not paid yet: the old Premium must not read as "payment done".
      await t.tap(find.text(l.checkAgain));
      await settle(t);
      expect(find.text(l.paySuccessTitle), findsNothing);
      expect(find.text(l.payPendingTitle), findsOneWidget);

      // Paid: the end date moved.
      final after = await signer.sign(until: '2027-02-14T09:00:00Z');
      fake.on('GET', '/premium', (_) => (200, after));
      await t.tap(find.text(l.checkAgain));
      await settle(t);
      expect(find.text(l.paySuccessTitle), findsOneWidget);
    },
  );

  group('the answer to a payment gets lost', () {
    // The connection broke after the payment was sent: it may still go through.
    DioException droppedAfterSending(RequestOptions o) {
      const e = HttpException(
        'Connection closed before full header was received',
      );
      return DioException.connectionError(
        requestOptions: o,
        reason: e.message,
        error: e,
      );
    }

    Future<void> pay(WidgetTester t, FakeApi fake) async {
      await open(t, fake: fake);
      await t.enterText(find.byKey(const Key('wallet-number')), '612345678');
      await t.tap(find.text(l.payWith(r'$8')));
      await settle(t);
    }

    Future<FakeApi> payAndDrop(WidgetTester t, {FakeApi? fake}) async {
      final a = fake ?? api()
        ..on('POST', '/payments', (o) => throw droppedAfterSending(o));
      await pay(t, a);
      expect(find.text(l.payPendingTitle), findsOneWidget);
      return a;
    }

    testWidgets('dropped while waiting: never says it failed', (t) async {
      await payAndDrop(t);
      expect(find.text(l.payFailedGeneric), findsNothing);
    });

    testWidgets('the socket broke while waiting: never says it failed', (
      t,
    ) async {
      final fake = api()
        ..on(
          'POST',
          '/payments',
          (o) => throw DioException(
            requestOptions: o,
            error: const SocketException('Software caused connection abort'),
          ),
        );
      await pay(t, fake);
      expect(find.text(l.payPendingTitle), findsOneWidget);
    });

    testWidgets('the web server gave up waiting: never says it failed', (
      t,
    ) async {
      final fake = api()
        ..on('POST', '/payments', (_) => (504, '<h1>Gateway Timeout</h1>'));
      await pay(t, fake);
      expect(find.text(l.payPendingTitle), findsOneWidget);
    });

    testWidgets('no internet at all: nothing was sent, so it failed', (
      t,
    ) async {
      final fake = api()
        ..on('POST', '/payments', (o) {
          const e = SocketException('Failed host lookup');
          throw DioException.connectionError(
            requestOptions: o,
            reason: e.message,
            error: e,
          );
        });
      await pay(t, fake);
      expect(find.text(l.payFailedGeneric), findsOneWidget);
    });

    testWidgets('"Check again" says so when the payment did not go through', (
      t,
    ) async {
      final fake = await payAndDrop(t);
      final free = await signer.sign(active: false, until: null);
      fake
        ..on('GET', '/premium', (_) => (200, free))
        ..on(
          'GET',
          '/payments',
          (_) => (
            200,
            {
              'payments': [payment(status: 'failed')],
            },
          ),
        );
      await t.tap(find.text(l.checkAgain));
      await settle(t);
      expect(find.text(l.payFailedGeneric), findsOneWidget);
      expect(find.text(l.payWith(r'$8')), findsOneWidget);
    });

    testWidgets('"Check again" follows a payment that is still waiting', (
      t,
    ) async {
      final fake = await payAndDrop(t);
      final free = await signer.sign(active: false, until: null);
      fake
        ..on('GET', '/premium', (_) => (200, free))
        ..on(
          'GET',
          '/payments',
          (_) => (
            200,
            {
              'payments': [payment(status: 'pending')],
            },
          ),
        );
      await t.tap(find.text(l.checkAgain));
      await settle(t);
      expect(find.text(l.payPendingTitle), findsOneWidget);

      // Then the student says no on the phone.
      fake.on(
        'GET',
        '/payments/7',
        (_) => (
          200,
          {'payment': payment(status: 'failed', message: 'Cancelled.')},
        ),
      );
      await t.tap(find.text(l.checkAgain));
      await settle(t);
      expect(find.text('Cancelled.'), findsOneWidget);
    });

    testWidgets('"Check again" finds it paid', (t) async {
      final fake = await payAndDrop(t);
      final on = await signer.sign();
      fake
        ..on('GET', '/premium', (_) => (200, on))
        ..on(
          'GET',
          '/payments',
          (_) => (
            200,
            {
              'payments': [payment()],
            },
          ),
        );
      await t.tap(find.text(l.checkAgain));
      await settle(t);
      expect(find.text(l.paySuccessTitle), findsOneWidget);
    });
  });

  testWidgets('Restore asks the server again', (t) async {
    final signed = await signer.sign();
    final fake = api()..on('GET', '/premium', (_) => (200, signed));
    await open(t, fake: fake);
    await t.tap(find.text(l.restore));
    await settle(t);
    expect(find.text(l.premiumEnds('14 Dec 2027')), findsWidgets);
  });

  testWidgets('signed out: the button asks to sign in first', (t) async {
    await open(t, prefs: {'onboarding_done': true});
    await t.tap(find.text(l.signInToPay));
    await settle(t);
    expect(find.text(l.continueWithGoogle), findsOneWidget);
  });

  testWidgets('payment history lists receipts, and a receipt opens', (t) async {
    final fake = api()
      ..on(
        'GET',
        '/payments',
        (_) => (
          200,
          {
            'payments': [
              payment(),
              payment(id: 6, status: 'failed', plan: 'monthly'),
            ],
          },
        ),
      );
    await pumpApp(t, prefs: signedInPrefs, api: fake, location: '/payments');
    expect(find.text(l.statusPaid), findsOneWidget);
    expect(find.text(l.statusFailed), findsOneWidget);

    await t.tap(find.text(l.statusPaid));
    await settle(t);
    expect(find.text('DS-ABC123'), findsOneWidget);
    expect(find.text('T-991'), findsOneWidget);
    expect(find.text('2526•••5678'), findsOneWidget);
  });

  group('after sign-in', () {
    Future<void> signIn(WidgetTester t, Map<String, Object?> premium) async {
      final fake = api()
        ..on(
          'POST',
          '/auth/google',
          (_) => (
            200,
            {
              'token': 'api-token-1',
              'user': {'id': 1, 'name': 'Amina Hassan', 'email': 'a@x.com'},
            },
          ),
        )
        ..on('GET', '/premium', (_) => (200, premium));
      await pumpApp(
        t,
        prefs: {'onboarding_done': true},
        api: fake,
        location: '/sign-in',
        overrides: [
          premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
        ],
      );
      await t.tap(find.text(l.continueWithGoogle));
      await settle(t);
    }

    testWidgets('the Premium offer shows once', (t) async {
      await signIn(t, await signer.sign(active: false, until: null));
      expect(find.byKey(const Key('premium-screen')), findsOneWidget);
    });

    testWidgets('no offer for a student who already has Premium', (t) async {
      await signIn(t, await signer.sign());
      expect(find.byKey(const Key('premium-screen')), findsNothing);
    });
  });

  group('profile and reminders', () {
    Future<void> withPremium(
      WidgetTester t,
      String until,
      String location,
    ) async {
      final signed = await signer.sign(until: until);
      await pumpApp(
        t,
        prefs: {...signedInPrefs, 'premium_status': jsonEncode(signed)},
        api: api(),
        location: location,
        overrides: [
          premiumPublicKeyProvider.overrideWithValue(signer.publicKeyB64),
        ],
      );
    }

    testWidgets('profile shows the Premium badge with the end date', (t) async {
      await withPremium(t, '2027-12-14T09:00:00Z', '/profile');
      expect(find.text(l.premiumActive), findsOneWidget);
      expect(find.text(l.premiumEnds('14 Dec 2027')), findsOneWidget);
    });

    testWidgets('profile offers Premium when there is none', (t) async {
      await pumpApp(t, prefs: signedInPrefs, api: api(), location: '/profile');
      expect(find.text(l.getPremium), findsOneWidget);
    });

    testWidgets('home reminds 3 days before Premium ends', (t) async {
      await withPremium(t, '2026-12-17T08:00:00Z', '/home');
      expect(find.text(l.premiumEndsInDays(3)), findsOneWidget);
    });

    testWidgets('home reminds on the last day', (t) async {
      await withPremium(t, '2026-12-14T20:00:00Z', '/home');
      expect(find.text(l.premiumEndsToday), findsOneWidget);
    });

    testWidgets('no reminder when the end is far away', (t) async {
      await withPremium(t, '2027-12-14T09:00:00Z', '/home');
      expect(find.text(l.premiumEndsToday), findsNothing);
      expect(find.textContaining('ends in'), findsNothing);
    });
  });
}
