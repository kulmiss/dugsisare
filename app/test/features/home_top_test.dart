import 'dart:convert';

import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

/// The top of Home: the date beside the buttons, the greeting under them.
void main() {
  final l = AppLocalizationsEn();
  final chip = find.byKey(const Key('streak-chip'));
  final bell = find.byKey(const Key('notification-bell'));
  // The longest date, with the longest greeting.
  final longDay = DateTime(2026, 9, 30, 14);

  Future<void> open(
    WidgetTester t, {
    String? name = 'Hashim Ali',
    Size screen = const Size(384, 832),
    double text = 1,
    DateTime? now,
  }) => pumpApp(
    t,
    prefs: {
      'onboarding_done': true,
      if (name != null)
        'auth_user': jsonEncode({
          'id': 1,
          'name': name,
          'email': 'student@example.com',
        }),
    },
    api: FakeApi()
      ..on('GET', '/catalog', (_) => (200, catalogJson))
      ..on('GET', '/config', (_) => (200, configJson))
      ..on('GET', '/progress', (_) => (200, progressJson)),
    screen: screen,
    textScale: text,
    now: now ?? longDay,
    location: '/home',
  );

  testWidgets('the greeting is on one line, under the date and the buttons', (
    t,
  ) async {
    await open(t);
    final greeting = find.text(l.greetingName(l.goodAfternoon, 'Hashim'));
    expect(t.getSize(greeting).height, lessThan(40));
    final date = find.text('Wednesday, 30 September');
    expect(t.getSize(date).height, lessThan(20));
    for (final f in [date, chip, bell]) {
      expect(t.getRect(f).bottom, lessThanOrEqualTo(t.getRect(greeting).top));
    }
    expect(t.getCenter(date).dy, closeTo(t.getCenter(bell).dy, 1));
  });

  testWidgets('a narrow phone gets a shorter date, on one line', (t) async {
    await open(t, screen: const Size(360, 740));
    final date = find.text('Wed, 30 September');
    expect(t.getSize(date).height, lessThan(20));
    expect(t.getRect(date).right, lessThan(t.getRect(chip).left));
  });

  for (final text in [1.5, 2.0]) {
    testWidgets('text x$text: the date goes under the buttons', (t) async {
      await open(
        t,
        name: 'Abdirahmaan Maxamed',
        screen: const Size(320, 568),
        text: text,
      );
      final date = find.text('Wednesday, 30 September');
      expect(t.getRect(date).top, greaterThanOrEqualTo(t.getRect(bell).bottom));
      expect(chip, findsOneWidget);
    });
  }

  testWidgets('signed out: the date and the greeting, no buttons', (t) async {
    await open(t, name: null);
    expect(find.text('Wednesday, 30 September'), findsOneWidget);
    expect(find.text(l.goodAfternoon), findsOneWidget);
    expect(bell, findsNothing);
    expect(chip, findsNothing);
  });

  testWidgets('the streak opens Progress and the initials open Profile', (
    t,
  ) async {
    await open(t);
    int tab() =>
        t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;
    await t.tap(chip);
    await settle(t);
    expect(tab(), 1);
    await t.tap(find.text(l.navHome));
    await settle(t);
    await t.tap(find.text('HA'));
    await settle(t);
    expect(tab(), 3);
  });
}
