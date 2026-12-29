import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/fade_in.dart';
import '../../l10n/gen/app_localizations.dart';
import '../update/update_controller.dart';

/// Bottom navigation with Home, Progress, Downloads and Profile.
/// Progress leaves the bar while the admin has it switched off.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const progressBranch = 1;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  StatefulNavigationShell get shell => widget.shell;

  @override
  void initState() {
    super.initState();
    // After the first frame: opening the app does not wait for Google Play.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(updateControllerProvider.notifier)
          .checkOnce(
            // Only on a tab, not over a quiz, a payment or the reader.
            mayAsk: () =>
                mounted && (ModalRoute.of(context)?.isCurrent ?? false),
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final showProgress = ref.watch(featuresProvider.select((f) => f.progress));
    final destinations = [
      NavigationDestination(
        icon: const Icon(Icons.home_outlined),
        selectedIcon: const Icon(Icons.home),
        label: l.navHome,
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
    // Bar position -> branch index.
    final branches = [
      for (var i = 0; i < destinations.length; i++)
        if (showProgress || i != AppShell.progressBranch) i,
    ];
    final selected = branches.indexOf(shell.currentIndex);
    if (selected < 0) {
      // The open tab was just switched off: go Home.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) shell.goBranch(0);
      });
    }
    return Scaffold(
      body: FadeIn(trigger: shell.currentIndex, child: shell),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.ds.hairline)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (ref.watch(updateControllerProvider)) const _UpdateReadyBar(),
            // On a narrow phone with large text "Downloads" would not fit on one line.
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: (MediaQuery.sizeOf(context).width / 280).clamp(
                1.0,
                1.3,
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
          ],
        ),
      ),
    );
  }
}

/// Above the tabs once Google Play has downloaded a new version.
class _UpdateReadyBar extends ConsumerWidget {
  const _UpdateReadyBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    return ColoredBox(
      key: const Key('update-ready'),
      color: c.accentSoft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
        child: Row(
          children: [
            Icon(Icons.system_update_outlined, size: 18, color: c.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l.updateReady,
                style: Theme.of(context).textTheme.bodyMedium!
                    .copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: ref.read(updateControllerProvider.notifier).restart,
              child: Text(l.updateRestart),
            ),
          ],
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
