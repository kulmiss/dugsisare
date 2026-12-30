import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../core/content/content_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import '../update/update_controller.dart';

/// Covers the whole app when the admin's minimum version is newer than this app.
class AppGate extends ConsumerWidget {
  const AppGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final min = ref.watch(configProvider).value?.minAppVersion;
    final mine = ref.watch(appVersionProvider);
    if (min != null && isOlderVersion(mine, min)) {
      return const UpdateRequiredScreen();
    }
    return child;
  }
}

class UpdateRequiredScreen extends ConsumerWidget {
  const UpdateRequiredScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: FillOrScroll(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(),
                  const LogoMark(size: 48),
                  const SizedBox(height: 24),
                  Text(
                    l.updateTitle,
                    style: t.headlineSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l.updateBody,
                    style: t.bodyLarge!.copyWith(color: c.muted, height: 1.4),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () =>
                        ref.read(updateControllerProvider.notifier).updateNow(),
                    child: Text(l.updateButton),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
