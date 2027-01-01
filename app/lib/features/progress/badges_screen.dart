import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/sign_in_screen.dart';
import '../premium/premium_access.dart';
import 'badge_widgets.dart';
import 'confetti.dart';
import 'progress_models.dart';
import 'progress_repository.dart';
import 'progress_widgets.dart';

/// All 100 badges in their groups. A tap says how to earn one.
/// Confetti falls when there are more than at the last visit.
class BadgesScreen extends ConsumerStatefulWidget {
  const BadgesScreen({super.key});

  @override
  ConsumerState<BadgesScreen> createState() => _BadgesScreenState();
}

class _BadgesScreenState extends ConsumerState<BadgesScreen> {
  List<Color>? _confetti;

  @override
  void initState() {
    super.initState();
    ref.listenManual(badgesProvider, (_, next) {
      final list = next.value;
      if (list == null || next.isLoading) return;
      final isNew = ref.read(progressRepositoryProvider).seeBadges(list.earned);
      if (!isNew || _confetti != null) return;
      // After this frame: the page may be building now.
      Future.microtask(() {
        // Not for students who switched animations off on their phone.
        if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
        final dark = Theme.of(context).brightness == Brightness.dark;
        setState(
          () => _confetti = {
            for (final b in list.badges) badgeColor(b.key, dark: dark),
          }.toList(),
        );
      });
    }, fireImmediately: true);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final signedIn = ref.watch(authControllerProvider) is SignedIn;
    final page = SafeArea(
      child: PhoneWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            const SizedBox(height: 16),
            Row(
              children: [
                SquareIconButton(
                  icon: Icons.chevron_left,
                  onTap: () =>
                      context.canPop() ? context.pop() : context.go('/home'),
                ),
                const SizedBox(width: 14),
                Expanded(child: Text(l.badgesTitle, style: t.titleLarge)),
              ],
            ),
            const SizedBox(height: 16),
            if (!signedIn) ...[
              Text(l.signInBody, style: t.bodyMedium),
              const SizedBox(height: 16),
              const GoogleButton(),
            ] else
              ...switch (ref.watch(badgesProvider)) {
                AsyncValue(:final value?) => _groups(context, value),
                AsyncError() => [
                  LoadError(
                    message: l.couldNotLoad,
                    retryLabel: l.tryAgain,
                    onRetry: () => ref.invalidate(badgesProvider),
                  ),
                ],
                _ => const [
                  Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ],
              },
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
    return Scaffold(
      body: Stack(
        children: [
          page,
          if (_confetti case final colors?)
            Positioned.fill(
              key: const Key('confetti'),
              child: Confetti(colors: colors),
            ),
        ],
      ),
    );
  }

  List<Widget> _groups(BuildContext context, BadgeList list) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final premium = ref.watch(premiumActiveProvider);
    final access = ref.watch(accessProvider);
    bool locked(EarnableBadge b) =>
        !b.earned &&
        !premium &&
        (b.group == 'premium' ||
            (b.counts == 'mistake_sets' && access.mistakesPremium) ||
            ((b.counts == 'topic_sets' || b.counts == 'strong_topics') &&
                access.topicsPremium));
    final perRow = MediaQuery.textScalerOf(context).scale(10) > 14 ? 2 : 3;
    return [
      Text(l.badgesCount(list.earned, list.total), style: t.headlineSmall),
      const SizedBox(height: 10),
      GoalBar(fraction: list.total == 0 ? 0 : list.earned / list.total),
      for (final MapEntry(key: group, value: all) in list.groups.entries)
        // A newer server can have badges this app has no name for.
        if (all.where((b) => l.badgeName(b.key).isNotEmpty).toList()
            case final badges when badges.isNotEmpty) ...[
          SectionLabel(
            l.badgeGroup(group),
            trailing: Text(
              l.badgeProgress(
                '${badges.where((b) => b.earned).length}',
                '${badges.length}',
              ),
              style: t.bodySmall,
            ),
          ),
          for (var i = 0; i < badges.length; i += perRow)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var j = i; j < i + perRow; j++)
                  Expanded(
                    child: j < badges.length
                        ? BadgeTile(badge: badges[j], locked: locked(badges[j]))
                        : const SizedBox(),
                  ),
              ],
            ),
        ],
    ];
  }
}

/// "320 of 500", or "72% of 80%" for a score.
String badgeProgressText(AppLocalizations l, EarnableBadge b) {
  final unit = b.counts == 'best_score' ? '%' : '';
  return l.badgeProgress(
    '${formatCount(b.progress)}$unit',
    '${formatCount(b.target)}$unit',
  );
}

class BadgeTile extends StatelessWidget {
  const BadgeTile({super.key, required this.badge, required this.locked});
  final EarnableBadge badge;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final l = AppLocalizations.of(context);
    final b = badge;
    final name = l.badgeName(b.key);
    final steps = !b.earned && b.target > 1;
    return Semantics(
      container: true,
      button: true,
      label: [
        name,
        if (b.earned) l.badgeIsEarned else l.badgeIsNotEarned,
        if (locked) l.badgeNeedsPremium,
        if (steps) badgeProgressText(l, b),
      ].join(', '),
      excludeSemantics: true,
      onTap: () => _show(context),
      child: GestureDetector(
        key: Key('badge-${b.key}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _show(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: Column(
            children: [
              BadgeMedal(badge: b.key, earned: b.earned, locked: locked),
              const SizedBox(height: 8),
              Text(
                name,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: b.earned ? c.text : c.muted,
                ),
              ),
              if (steps) ...[
                const SizedBox(height: 2),
                Text(
                  badgeProgressText(l, b),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.ds.surface,
    builder: (_) => _BadgeSheet(badge: badge, locked: locked),
  );
}

class _BadgeSheet extends StatelessWidget {
  const _BadgeSheet({required this.badge, required this.locked});
  final EarnableBadge badge;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final b = badge;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: BadgeMedal(
                badge: b.key,
                earned: b.earned,
                locked: locked,
                size: 88,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              l.badgeName(b.key),
              textAlign: TextAlign.center,
              style: t.titleLarge!.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              l.badgeHow(b.counts, b.target, formatCount(b.target)),
              textAlign: TextAlign.center,
              style: t.bodyMedium,
            ),
            const SizedBox(height: 16),
            if (b.earnedAt case final at?)
              Text(
                l.badgeEarnedOn(formatDate(at)),
                textAlign: TextAlign.center,
                style: t.bodySmall,
              )
            else if (b.target > 1) ...[
              GoalBar(fraction: b.progress / b.target),
              const SizedBox(height: 8),
              Text(
                badgeProgressText(l, b),
                textAlign: TextAlign.center,
                style: t.bodySmall,
              ),
            ],
            if (locked) ...[
              const SizedBox(height: 16),
              Text(
                l.badgeNeedsPremiumBody,
                textAlign: TextAlign.center,
                style: t.bodySmall,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  final router = GoRouter.of(context);
                  Navigator.pop(context);
                  router.push('/premium');
                },
                child: Text(l.seePremium),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
