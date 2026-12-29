import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A tap on a notification, or one that arrives while the app is open.
class PushMessage {
  const PushMessage({this.title, this.body, this.data = const {}});
  final String? title;
  final String? body;
  final Map<String, dynamic> data;
}

/// Push notifications through Firebase. Without google-services.json in the build
/// every call quietly does nothing, so the app works the same, just without push.
abstract class PushService {
  /// True once Firebase is ready on this phone.
  Future<bool> start();
  Future<bool> requestPermission();
  Future<String?> token();
  Stream<String> get onTokenRefresh;
  Future<void> subscribe(String topic);
  Future<void> unsubscribe(String topic);

  /// Messages that arrive while the app is open.
  Stream<PushMessage> get onForeground;

  /// Notifications the student tapped (also the one that opened the app).
  Stream<PushMessage> get onOpened;
}

class FirebasePushService implements PushService {
  /// [init] connects to Firebase and starts listening. Tests pass their own.
  FirebasePushService({@visibleForTesting Future<void> Function()? init})
    : _customInit = init;
  final Future<void> Function()? _customInit;

  bool? _ready;
  Future<bool>? _starting;
  final _opened = StreamController<PushMessage>.broadcast();

  static PushMessage _from(RemoteMessage m) => PushMessage(
    title: m.notification?.title,
    body: m.notification?.body,
    data: m.data,
  );

  @override
  Future<bool> start() => _starting ??= _start();

  /// Runs once, also when two parts of the app ask at the same time. Twice would
  /// mean two listeners, and every tapped notification would open two screens.
  Future<bool> _start() async {
    try {
      await (_customInit ?? _init)();
      return _ready = true;
    } catch (e) {
      debugPrint('Push is off: $e');
      return _ready = false;
    }
  }

  Future<void> _init() async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _opened.add(_from(m)));
    final first = await FirebaseMessaging.instance.getInitialMessage();
    if (first != null) {
      // Let the app build its first screen before moving.
      Future<void>.delayed(
        const Duration(milliseconds: 600),
        () => _opened.add(_from(first)),
      );
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!await start()) return false;
    try {
      final s = await FirebaseMessaging.instance.requestPermission();
      return s.authorizationStatus == AuthorizationStatus.authorized ||
          s.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> token() async {
    if (!await start()) return null;
    try {
      // Registration tokens are still the default on Android; the newer
      // installation-ID mode is opt-in and would turn this off.
      // ignore: deprecated_member_use
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null; // offline, or Google Play services missing
    }
  }

  @override
  Stream<String> get onTokenRefresh => _ready == true
      // ignore: deprecated_member_use
      ? FirebaseMessaging.instance.onTokenRefresh
      : const Stream.empty();

  @override
  Future<void> subscribe(String topic) async {
    if (!await start()) return;
    try {
      await FirebaseMessaging.instance.subscribeToTopic(topic);
    } catch (_) {}
  }

  @override
  Future<void> unsubscribe(String topic) async {
    if (!await start()) return;
    try {
      await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
    } catch (_) {}
  }

  @override
  Stream<PushMessage> get onForeground => _ready == true
      ? FirebaseMessaging.onMessage.map(_from)
      : const Stream.empty();

  @override
  Stream<PushMessage> get onOpened => _opened.stream;
}

/// Tests use a fake that does nothing.
class NoPushService implements PushService {
  const NoPushService();
  @override
  Future<bool> start() async => false;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<String?> token() async => null;
  @override
  Stream<String> get onTokenRefresh => const Stream.empty();
  @override
  Future<void> subscribe(String topic) async {}
  @override
  Future<void> unsubscribe(String topic) async {}
  @override
  Stream<PushMessage> get onForeground => const Stream.empty();
  @override
  Stream<PushMessage> get onOpened => const Stream.empty();
}

final pushServiceProvider = Provider<PushService>(
  (ref) => FirebasePushService(),
);
