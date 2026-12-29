import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/choice_list.dart';
import '../../l10n/gen/app_localizations.dart';
import 'region_controller.dart';

/// All regions in a sheet, the current one ticked.
Future<void> showRegionSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.ds.background,
      builder: (_) => const _RegionSheet(),
    );

class _RegionSheet extends ConsumerWidget {
  const _RegionSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(regionChoiceProvider);
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
        children: [
          Text(
            AppLocalizations.of(context).regionQuestion,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          for (final MapEntry(:key, :value) in regions.entries)
            ChoiceRow(
              key: Key('region-option-$key'),
              label: value,
              selected: key == picked,
              onTap: () {
                ref.read(regionChoiceProvider.notifier).pick(key);
                Navigator.of(context).pop();
              },
            ),
        ],
      ),
    );
  }
}
