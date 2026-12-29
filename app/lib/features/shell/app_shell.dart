import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/fade_in.dart';
import '../../l10n/gen/app_localizations.dart';

/// Bottom navigation with Home, Library, Progress, Downloads and Profile.
/// Progress leaves the bar while the admin has it switched off.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const progressBranch = 2;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final showProgress = ref.watch(featuresProvider.select((f) => f.progress));
    // Bar position -> branch index.
    final branches = [
      for (var i = 0; i < 5; i++)
        if (showProgress || i != progressBranch) i,
    ];
    final selected = branches.indexOf(shell.currentIndex);
    if (selected < 0) {
      // The open tab was just switched off: go Home.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) shell.goBranch(0);
      });
    }
    final destinations = [
      NavigationDestination(
        icon: const Icon(Icons.home_outlined),
        selectedIcon: const Icon(Icons.home),
        label: l.navHome,
      ),
      NavigationDestination(
        icon: const Icon(Icons.grid_view_outlined),
        selectedIcon: const Icon(Icons.grid_view),
        label: l.navLibrary,
      ),
      NavigationDestination(
        icon: const Icon(Icons.insights_outlined),
        selectedIcon: const Icon(Icons.insights),
        label: l.navProgress,
      ),
      NavigationDestination(
        icon: const Icon(Icons.download_outlined),
        selectedIcon: const Icon(Icons.download),
        label: l.navDownloads,
      ),
      NavigationDestination(
        icon: const Icon(Icons.person_outline),
        selectedIcon: const Icon(Icons.person),
        label: l.navProfile,
      ),
    ];
    return Scaffold(
      body: FadeIn(trigger: shell.currentIndex, child: shell),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.ds.hairline)),
        ),
        child: NavigationBar(
          selectedIndex: selected < 0 ? 0 : selected,
          onDestinationSelected: (i) {
            HapticFeedback.selectionClick();
            final b = branches[i];
            shell.goBranch(b, initialLocation: b == shell.currentIndex);
          },
          destinations: [for (final b in branches) destinations[b]],
        ),
      ),
    );
  }
}

/// Large page title used at the top of each tab.
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 24, 0, 8),
    child: Text(text, style: Theme.of(context).textTheme.headlineMedium),
  );
}
