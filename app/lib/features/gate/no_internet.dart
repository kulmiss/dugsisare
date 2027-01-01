import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';

/// Shown when something needs internet and is not on the phone. Says what still works.
class NoInternetView extends StatelessWidget {
  const NoInternetView({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    return FillOrScroll(
      child: Padding(
        key: const Key('no-internet'),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SquareIconButton(
              icon: Icons.chevron_left,
              onTap: () =>
                  context.canPop() ? context.pop() : context.go('/home'),
            ),
            const Spacer(),
            Icon(Icons.wifi_off_outlined, size: 34, color: context.ds.muted),
            const SizedBox(height: 16),
            Text(l.noInternetTitle, style: t.headlineSmall),
            const SizedBox(height: 8),
            Text(
              l.noInternetBody,
              style: t.bodyMedium!.copyWith(color: context.ds.muted),
            ),
            const Spacer(),
            FilledButton(onPressed: onRetry, child: Text(l.tryAgain)),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => context.go('/downloads'),
              child: Text(l.goToDownloads),
            ),
          ],
        ),
      ),
    );
  }
}
