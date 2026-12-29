import 'dart:async';

import 'package:dugsisare/features/notifications/push_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

class _OpenAppPush extends NoPushService {
  _OpenAppPush({required this.allowed});

  /// Whether the phone lets the app show notifications.
  final bool allowed;
  final arriving = StreamController<PushMessage>.broadcast();
  final shown = <PushMessage>[];

  @override
  Future<bool> start() async => true;
  @override
  Stream<PushMessage> get onForeground => arriving.stream;
  @override
  Future<bool> show(PushMessage m) async {
    if (allowed) shown.add(m);
    return allowed;
  }
}

const _message = PushMessage(
  id: 'm1',
  title: 'Exam week',
  body: 'Good luck!',
  data: {'type': 'announcements'},
);

void main() {
  Future<_OpenAppPush> receive(WidgetTester tester, bool allowed) async {
    final push = _OpenAppPush(allowed: allowed);
    addTearDown(push.arriving.close);
    await pumpApp(tester, prefs: signedInPrefs, push: push);
    push.arriving.add(_message);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    return push;
  }

  testWidgets('a push that arrives while the app is open is shown as a '
      'phone notification', (tester) async {
    final push = await receive(tester, true);
    expect(push.shown, [_message]);
    expect(find.text('Exam week · Good luck!'), findsNothing);
  });

  testWidgets('with phone notifications off it shows inside the app', (
    tester,
  ) async {
    final push = await receive(tester, false);
    expect(push.shown, isEmpty);
    expect(find.text('Exam week · Good luck!'), findsOneWidget);
  });

  group('FirebasePushService.show', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('com.kulmis.dugsisare/notifications');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('hands the message to Android', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });
      expect(await FirebasePushService().show(_message), isTrue);
      expect(calls.single.method, 'show');
      expect(calls.single.arguments, {
        'id': 'm1',
        'title': 'Exam week',
        'body': 'Good luck!',
      });
    });

    test('says no when Android cannot show it', () async {
      expect(await FirebasePushService().show(_message), isFalse);
    });
  });
}
