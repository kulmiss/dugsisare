import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Starts Crashlytics if this build has Firebase set up (google-services.json).
/// Without it the app runs normally and simply sends no crash reports.
Future<void> startCrashReports() async {
  if (kDebugMode) return;
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Crash reports are off: $e');
    return;
  }
  final c = FirebaseCrashlytics.instance;
  FlutterError.onError = c.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    c.recordError(error, stack, fatal: true);
    return true;
  };
}
