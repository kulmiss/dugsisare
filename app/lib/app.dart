import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/content/content_repository.dart';
import 'core/router/router.dart';
import 'core/settings/theme_mode.dart';
import 'core/theme/app_theme.dart';
import 'features/gate/update_required_screen.dart';
import 'features/invite/invites.dart';
import 'features/notifications/push_bridge.dart';
import 'features/quiz/saved_questions.dart';
import 'features/region/region_controller.dart';
import 'l10n/gen/app_localizations.dart';

class DugsiApp extends ConsumerWidget {
  const DugsiApp({super.key, this.themeModeOverride});

  /// Tests pin the theme. The real app follows the student's choice.
  final ThemeMode? themeModeOverride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Kept awake on every screen, so a region picked before sign-in is sent at sign-in.
    ref.listen(regionChoiceProvider, (_, _) {});
    ref.listen(subjectPrefetchProvider, (_, _) {});
    // So questions saved without internet are sent, and a new phone gets them.
    ref.listen(savedQuestionsProvider, (_, _) {});
    return MaterialApp.router(
      onGenerateTitle: (c) => AppLocalizations.of(c).appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeModeOverride ?? ref.watch(themeModeProvider),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: ref.watch(routerProvider),
      scaffoldMessengerKey: rootMessengerKey,
      builder: (context, child) => PushBridge(
        child: InviteBridge(child: AppGate(child: child!)),
      ),
    );
  }
}

/// Real theme and strings around a single screen. Used by golden tests.
class DugsiTestShell extends StatelessWidget {
  const DugsiTestShell({
    super.key,
    required this.child,
    this.brightness = Brightness.light,
  });
  final Widget child;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: brightness == Brightness.light ? AppTheme.light() : AppTheme.dark(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
}
