import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/api/api_client.dart';
import 'core/app_info.dart';
import 'core/crash_reports.dart';
import 'core/files/download_manager.dart';
import 'core/storage/prefs.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  startCrashReports();
  // Side by side: the first screen waits only for the slowest one.
  final (prefs, filesDir, info) = await (
    SharedPreferences.getInstance(),
    getApplicationSupportDirectory(), // app-private, not visible to other apps
    PackageInfo.fromPlatform(),
  ).wait;
  runApp(
    ProviderScope(
      retry: apiRetry,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        filesDirProvider.overrideWithValue(filesDir),
        appVersionProvider.overrideWithValue(info.version),
      ],
      child: const DugsiApp(),
    ),
  );
}
