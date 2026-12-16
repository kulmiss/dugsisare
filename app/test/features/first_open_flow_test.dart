import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';

final l = AppLocalizationsEn();

void main() {
  testWidgets('first open shows 3 welcome screens, then Home', (t) async {
    await pumpApp(t);
    expect(find.text(l.welcome1Title), findsOneWidget);
    await t.tap(find.text(l.next));
    await t.pumpAndSettle();
    expect(find.text(l.welcome2Title), findsOneWidget);
    await t.tap(find.text(l.next));
    await t.pumpAndSettle();
    expect(find.text(l.welcome3Title), findsOneWidget);
    await t.tap(find.text(l.getStarted));
    await t.pumpAndSettle();
    expect(find.text(l.navHome), findsWidgets);
  });

  testWidgets('welcome screens are skipped after the first open', (t) async {
    await pumpApp(t, prefs: {'onboarding_done': true});
    expect(find.text(l.welcome1Title), findsNothing);
    expect(find.text(l.navHome), findsWidgets);
  });

  testWidgets('a student can browse tabs before signing in', (t) async {
    await pumpApp(t, prefs: {'onboarding_done': true});
    await t.tap(find.text(l.navLibrary));
    await t.pumpAndSettle();
    expect(find.text(l.libraryTitle), findsWidgets);
    await t.tap(find.text(l.navProfile));
    await t.pumpAndSettle();
    expect(find.text(l.continueWithGoogle), findsOneWidget);
  });
}
