import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';

/// Shown in place of a section that is for Premium students: what it does and the price.
class PremiumGate extends ConsumerWidget {
  const PremiumGate({super.key, required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final config = ref.watch(configProvider).value ?? AppConfig.fallback;
    return Hairline(
      key: const Key('premium-gate'),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.lock_outline, size: 18, color: c.accent),
              const SizedBox(width: 8),
              Tag(l.premium.toUpperCase()),
            ],
          ),
          const SizedBox(height: 10),
          Text(title, style: t.titleMedium!.copyWith(fontSize: 18)),
          const SizedBox(height: 4),
          Text(body, style: t.bodySmall),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => context.open('/premium'),
            child: Text(l.seePremium),
          ),
          const SizedBox(height: 10),
          Text(
            l.fromPrice(formatUsd(double.tryParse(config.priceMonthly) ?? 1)),
            textAlign: TextAlign.center,
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }
}
