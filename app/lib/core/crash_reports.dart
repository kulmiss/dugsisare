import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Starts Crashlytics if this build has Firebase set up (google-services.json).
/// Without it the app runs normally and simply sends no crash reports.
///
/// Returns at once, so the first screen does not wait for Firebase. An error that
/// happens before Firebase is ready is reported as soon as it is.
void startCrashReports() {
  if (kDebugMode) return;
  final ready = _start();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    ready.then((on) {
      if (on) FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    });
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('$error\n$stack');
    ready.then((on) {
      if (on) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      }
    });
    return true;
  };
}

Future<bool> _start() async {
  try {
    await Firebase.initializeApp();
    return true;
  } catch (e) {
    debugPrint('Crash reports are off: $e');
    return false;
  }
}
