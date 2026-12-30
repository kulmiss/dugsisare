import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';
import 'premium_access.dart';

/// Days from today to the day Premium ends (0 = ends today), or null if no Premium.
final premiumDaysLeftProvider = Provider<int?>((ref) {
  if (!ref.watch(premiumActiveProvider)) return null;
  final until = ref.watch(premiumControllerProvider)?.until;
  if (until == null) return null;
  final now = ref.watch(clockProvider)();
  final end = until.toLocal();
  // Dates in UTC: abroad, a local day can have 23 hours, which would count as no day.
  return DateTime.utc(
    end.year,
    end.month,
    end.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
});

/// Shown on Home from 3 days before Premium ends, up to the last day.
/// Premium does not renew by itself, so this is the student's reminder.
class PremiumReminder extends ConsumerWidget {
  const PremiumReminder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(premiumDaysLeftProvider);
    if (days == null || days < 0 || days > 3) return const SizedBox.shrink();
    // "Renew" makes no sense while the admin has paused buying.
    if (!ref.watch(featuresProvider).premiumPurchase) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Hairline(
        onTap: () => context.open('/premium'),
        child: Row(
          children: [
            Icon(Icons.schedule, size: 18, color: c.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                days == 0 ? l.premiumEndsToday : l.premiumEndsInDays(days),
                style: t.bodyMedium,
              ),
            ),
            Text(
              l.renew,
              style: t.labelLarge!.copyWith(
                color: c.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
