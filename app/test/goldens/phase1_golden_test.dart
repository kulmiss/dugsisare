import 'package:dugsisare/features/auth/sign_in_screen.dart';
import 'package:dugsisare/features/onboarding/welcome_screen.dart';
import 'package:dugsisare/features/splash/splash_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

void main() {
  for (final b in Brightness.values) {
    final name = b.name;

    testWidgets('splash $name', (t) async {
      setPhoneSize(t);
      await t.pumpWidget(themed(const SplashView(), brightness: b));
      await expectLater(
        find.byType(SplashView),
        matchesGoldenFile('phase1/splash_$name.png'),
      );
    });

    testWidgets('welcome $name', (t) async {
      setPhoneSize(t);
      await t.pumpWidget(
        ProviderScope(
          child: themed(WelcomeScreen(onDone: () {}), brightness: b),
        ),
      );
      await t.pumpAndSettle();
      await expectLater(
        find.byType(WelcomeScreen),
        matchesGoldenFile('phase1/welcome_$name.png'),
      );
    });

    testWidgets('sign in $name', (t) async {
      setPhoneSize(t);
      await t.pumpWidget(
        ProviderScope(child: themed(const SignInScreen(), brightness: b)),
      );
      await t.pumpAndSettle();
      await expectLater(
        find.byType(SignInScreen),
        matchesGoldenFile('phase1/sign_in_$name.png'),
      );
    });
  }
}
