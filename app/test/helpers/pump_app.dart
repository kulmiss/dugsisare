import 'package:dugsisare/app.dart';
import 'package:dugsisare/core/storage/prefs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Phone size used by every golden: 390 x 844 logical pixels.
const phoneSize = Size(390, 844);

void setPhoneSize(WidgetTester tester) {
  tester.view.physicalSize = phoneSize * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> pumpApp(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  ThemeMode themeMode = ThemeMode.light,
  List overrides = const [],
}) async {
  setPhoneSize(tester);
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        ...overrides,
      ],
      child: DugsiApp(themeModeOverride: themeMode),
    ),
  );
  await tester.pumpAndSettle();
}

/// Wraps one screen in the real theme, for golden tests of a single screen.
Widget themed(Widget child, {Brightness brightness = Brightness.light}) =>
    DugsiTestShell(brightness: brightness, child: child);
