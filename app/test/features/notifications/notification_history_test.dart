import 'dart:async';

import 'package:dugsisare/features/notifications/push_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

class _ArrivingPush extends NoPushService {
  final arriving = StreamController<PushMessage>.broadcast();
  @override
  Future<bool> start() async => true;
  @override
  Stream<PushMessage> get onForeground => arriving.stream;
  @override
  Future<bool> show(PushMessage m) async => true;
}

void main() {
  final bell = find.byKey(const Key('notification-bell'));
  bool dot(WidgetTester t) =>
      t.widget<Badge>(find.byKey(const Key('notification-dot'))).isLabelVisible;

  FakeApi api([Map<String, Object?>? history]) => FakeApi()
    ..on('GET', '/catalog', (_) => (200, catalogJson))
    ..on('GET', '/config', (_) => (200, configJson))
    ..on(
      'GET',
      '/notifications/history',
      (_) => (200, history ?? notificationHistoryJson),
    );

  testWidgets('the red dot goes away once the list was opened', (t) async {
    await pumpApp(t, prefs: signedInPrefs, api: api());
    expect(dot(t), isTrue);

    await t.tap(bell);
    await settle(t);
    expect(find.text('Exam week'), findsOneWidget);
    expect(find.text('Exams start on Saturday. Good luck!'), findsOneWidget);
    expect(find.byKey(const Key('new-3')), findsOneWidget);

    await t.pageBack();
    await settle(t);
    expect(dot(t), isFalse);

    await t.tap(bell);
    await settle(t);
    expect(find.byKey(const Key('new-3')), findsNothing);
  });

  testWidgets('only ones newer than the last visit are new', (t) async {
    await pumpApp(
      t,
      prefs: {...signedInPrefs, 'notifications_seen:1': 2},
      api: api(),
      location: '/home',
    );
    await t.tap(bell);
    await settle(t);
    expect(find.byKey(const Key('new-3')), findsOneWidget);
    expect(find.byKey(const Key('new-2')), findsNothing);
  });

  testWidgets('a notification that arrives while the app is open brings the '
      'dot back', (t) async {
    final push = _ArrivingPush();
    addTearDown(push.arriving.close);
    var history = <String, Object?>{'notifications': <Object>[]};
    final fake = api()
      ..on('GET', '/notifications/history', (_) => (200, history));
    await pumpApp(t, prefs: signedInPrefs, api: fake, push: push);
    expect(dot(t), isFalse);

    history = notificationHistoryJson;
    push.arriving.add(const PushMessage(id: 'm', title: 'Exam week'));
    await settle(t);
    expect(dot(t), isTrue);
  });

  testWidgets('a tap opens what the notification was about', (t) async {
    final fake = api()..on('GET', '/subjects/1', (_) => (200, subjectJson));
    await pumpApp(t, prefs: signedInPrefs, api: fake);
    await t.tap(bell);
    await settle(t);
    await t.tap(find.text('New exam paper'));
    await settle(t);
    expect(fake.requests.map((r) => r.path), contains('/subjects/1'));
    expect(find.text('Mathematics'), findsWidgets);
  });

  testWidgets('offline it shows the saved list', (t) async {
    await pumpApp(
      t,
      prefs: {
        ...signedInPrefs,
        'notification_history:1': '{"notifications":[{"id":1,"title":"Saved one","body":"b","data":{},"sent_at":"2026-12-13T08:00:00Z"}]}',
      },
      api: FakeApi()..on('GET', '/catalog', (_) => (200, catalogJson)),
    );
    await t.tap(bell);
    await settle(t);
    expect(find.text('Saved one'), findsOneWidget);
  });

  testWidgets('nothing sent yet', (t) async {
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api({'notifications': <Object>[]}),
    );
    expect(dot(t), isFalse);
    await t.tap(bell);
    await settle(t);
    expect(find.text('No notifications yet'), findsOneWidget);
  });

  testWidgets('no bell before signing in', (t) async {
    await pumpApp(t, prefs: {'onboarding_done': true}, api: api());
    expect(bell, findsNothing);
  });
}
