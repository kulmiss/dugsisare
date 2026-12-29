import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Counts which pages and features students use, so we know what to improve.
///
/// Many students are under 18. Never send anything about the person: no name, email,
/// account id, phone number, grade, region or quiz score. Only what was used.
/// The privacy page promises this.
abstract class Analytics {
  /// A page was opened, by its name ("subject"), never with an address or a title.
  void screen(String name);
  void event(String name, [Map<String, Object> details = const {}]);
}

/// Debug builds and tests count nothing.
class NoAnalytics implements Analytics {
  const NoAnalytics();
  @override
  void screen(String name) {}
  @override
  void event(String name, [Map<String, Object> details = const {}]) {}
}

/// Without google-services.json in the build every call quietly does nothing.
class FirebaseAppAnalytics implements Analytics {
  late final Future<FirebaseAnalytics?> _firebase = _start();

  Future<FirebaseAnalytics?> _start() async {
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      return FirebaseAnalytics.instance;
    } catch (e) {
      debugPrint('Analytics is off: $e');
      return null;
    }
  }

  Future<void> _send(Future<void> Function(FirebaseAnalytics a) send) async {
    try {
      final a = await _firebase;
      if (a != null) await send(a);
    } catch (e) {
      debugPrint('Analytics event not sent: $e');
    }
  }

  @override
  void screen(String name) =>
      unawaited(_send((a) => a.logScreenView(screenName: name)));

  @override
  void event(String name, [Map<String, Object> details = const {}]) =>
      unawaited(_send((a) => a.logEvent(name: name, parameters: details)));
}

final analyticsProvider = Provider<Analytics>(
  (_) => kDebugMode ? const NoAnalytics() : FirebaseAppAnalytics(),
);

/// "/subject/:id" becomes "subject", so all subjects count as one page.
String screenName(String routePattern) {
  final parts = routePattern
      .split('/')
      .where((p) => p.isNotEmpty && !p.startsWith(':'));
  return parts.isEmpty ? 'home' : parts.join('_').replaceAll('-', '_');
}
