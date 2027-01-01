import 'dart:io';

import 'package:dugsisare/app.dart';
import 'package:dugsisare/core/api/api_client.dart';
import 'package:dugsisare/core/app_info.dart';
import 'package:dugsisare/core/files/download_manager.dart';
import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/core/storage/prefs.dart';
import 'package:dugsisare/core/storage/secure_store.dart';
import 'package:dugsisare/core/widgets/format.dart';
import 'package:dugsisare/features/auth/auth_controller.dart';
import 'package:dugsisare/features/auth/google_auth.dart';
import 'package:dugsisare/features/notifications/push_service.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dugsisare/features/update/app_updater.dart';

import 'fake_api.dart';
import 'fake_updater.dart';

/// Phone size used by every golden: 390 x 844 logical pixels.
const phoneSize = Size(390, 844);

/// Fixed "now" so greetings and dates never change: Monday 14 Dec 2026, 09:00.
final fixedNow = DateTime(2026, 12, 14, 9);

const signedInPrefs = <String, Object>{
  'onboarding_done': true,
  'auth_user': '{"id":1,"name":"Amina Hassan","email":"amina@example.com"}',
};

void setPhoneSize(WidgetTester tester, [Size size = phoneSize]) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

class _NoGoogle implements GoogleAuth {
  @override
  Future<String> getIdToken() async => 'test-id-token';
  @override
  Future<void> signOut() async {}
}

/// Pumps the whole app with fakes: no network, no keystore, fixed clock.
Future<(FakeApi, ProviderContainer)> pumpApp(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  ThemeMode themeMode = ThemeMode.light,
  List overrides = const [],
  String? location,
  FakeApi? api,
  PushService push = const NoPushService(),
  FakeUpdater? updater,
  bool realInterceptors = false,
  DateTime? now,
  GoogleAuth? google,
  Size screen = phoneSize,
  double textScale = 1,
}) async {
  setPhoneSize(tester, screen);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final fake = api ?? FakeApi();
  final dir = Directory.systemTemp.createTempSync('app');
  addTearDown(() => dir.deleteSync(recursive: true));
  await tester.pumpWidget(
    ProviderScope(
      retry: apiRetry, // same as main.dart
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        // With realInterceptors the app's own Dio (sign-out, switches) talks to the fake.
        if (realInterceptors)
          httpAdapterProvider.overrideWithValue(fake)
        else
          dioProvider.overrideWithValue(fake.dio()),
        secureStoreProvider.overrideWithValue(
          MemorySecureStore({'api_token': 't'}),
        ),
        filesDirProvider.overrideWithValue(dir),
        clockProvider.overrideWithValue(() => now ?? fixedNow),
        googleAuthProvider.overrideWithValue(google ?? _NoGoogle()),
        deviceModelProvider.overrideWithValue(() async => 'Test Phone'),
        appVersionProvider.overrideWithValue('1.0.0'),
        pushServiceProvider.overrideWithValue(push),
        appUpdaterProvider.overrideWithValue(updater ?? FakeUpdater()),
        ...overrides,
      ],
      child: DugsiApp(themeModeOverride: themeMode),
    ),
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(DugsiApp)),
  );
  if (location != null) container.read(routerProvider).go(location);
  await settle(tester);
  return (fake, container);
}

/// pumpAndSettle that also lets fake network futures finish.
/// Real file and crypto work needs real time, so this mixes real waits with frames.
/// It does not wait for spinners (a running download keeps one going).
Future<void> settle(WidgetTester tester, {int rounds = 8}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Taps Pay on the Premium page, types [number] in the dialog and taps Pay there.
Future<void> payFrom(
  WidgetTester t,
  String number, {
  String price = r'$8',
}) async {
  final pay = find.text(AppLocalizationsEn().payWith(price));
  await t.ensureVisible(pay);
  await t.pump();
  await t.tap(pay);
  await settle(t, rounds: 2);
  await t.enterText(find.byKey(const Key('wallet-number')), number);
  await t.pump();
  await t.tap(find.byKey(const Key('wallet-pay')));
  await settle(t);
}

/// Wraps one screen in the real theme, for golden tests of a single screen.
Widget themed(Widget child, {Brightness brightness = Brightness.light}) =>
    DugsiTestShell(brightness: brightness, child: child);

/// A download manager with preset states, for goldens.
class PresetDownloads extends DownloadManager {
  PresetDownloads(this.preset);
  final Map<String, DownloadState> preset;
  @override
  Map<String, DownloadState> build() => preset;
}

/// Scrolls the list with this storage key until [f] is in the middle of it.
Future<void> scrollListTo(WidgetTester tester, String list, Finder f) async {
  await tester.scrollUntilVisible(
    f,
    100,
    scrollable: find.descendant(
      of: find.byKey(PageStorageKey(list)),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(f), alignment: 0.5),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

/// Scrolls until [f] is in the middle of the screen, clear of the tab bar.
Future<void> scrollToCenter(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 200);
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(f), alignment: 0.5),
  );
  await tester.pump(const Duration(milliseconds: 100));
}
