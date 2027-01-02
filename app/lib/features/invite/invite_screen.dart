import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/models.dart';
import '../../core/external/external_actions.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/sign_in_screen.dart';
import '../gate/feature_gate.dart';
import 'invites.dart';

/// Shows [child] only while the admin has Invite friends switched on.
class InviteGate extends ConsumerWidget {
  const InviteGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(inviteTermsProvider) == null
      ? const Scaffold(body: SafeArea(child: FeatureOffView(showBack: true)))
      : child;
}

/// The link to share, and what it earned so far. Only numbers, never who came.
class InviteScreen extends ConsumerWidget {
  const InviteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final signedIn = ref.watch(authControllerProvider) is SignedIn;
    final terms = ref.watch(inviteTermsProvider)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.inviteTitle)),
      body: PhoneWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: !signedIn
              ? [
                  ..._hero(context, terms),
                  const SizedBox(height: 20),
                  const GoogleButton(),
                  const SizedBox(height: 10),
                  Text(
                    l.inviteSignIn,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ]
              : switch (ref.watch(inviteStatusProvider)) {
                  AsyncValue(:final value?) => _mine(context, ref, value),
                  AsyncError() => [
                    ..._hero(context, terms),
                    LoadError(
                      message: l.couldNotLoad,
                      retryLabel: l.tryAgain,
                      onRetry: () => ref.invalidate(inviteStatusProvider),
                    ),
                  ],
                  _ => [
                    ..._hero(context, terms),
                    const SizedBox(height: 20),
                    const SkeletonCards(),
                  ],
                },
        ),
      ),
    );
  }

  List<Widget> _hero(
    BuildContext context,
    InviteTerms terms, {
    bool allEarned = false,
  }) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final (title, body) = allEarned
        ? (
            l.inviteAllEarned(terms.maxDays!),
            l.inviteAllEarnedBody(terms.friendDays),
          )
        : (
            terms.days == terms.friendDays
                ? l.inviteHeroSame(terms.days)
                : l.inviteHeroDiffer(terms.days, terms.friendDays),
            terms.questions > 0
                ? l.inviteBodyQuestions(terms.questions)
                : l.inviteBody,
          );
    return [
      Text(
        title,
        style: t.headlineMedium!.copyWith(height: 1.2),
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5),
      ),
      const SizedBox(height: 8),
      Text(
        body,
        style: t.bodyMedium!.copyWith(color: context.ds.muted, height: 1.5),
      ),
    ];
  }

  List<Widget> _mine(BuildContext context, WidgetRef ref, InviteStatus s) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final max = s.terms.maxDays;
    Widget number(int n, String label) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$n',
              style: t.titleLarge!.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(label, style: t.bodySmall),
          ],
        ),
      ),
    );
    final copy = OutlinedButton.icon(
      onPressed: () async {
        final messenger = ScaffoldMessenger.of(context);
        await Clipboard.setData(ClipboardData(text: s.link));
        messenger.showSnackBar(SnackBar(content: Text(l.inviteCopied)));
      },
      icon: const Icon(Icons.copy_outlined, size: 18),
      label: Text(l.inviteCopy),
    );
    final pictures = OutlinedButton.icon(
      onPressed: () => context.open('/invite/pictures'),
      icon: const Icon(Icons.image_outlined, size: 18),
      label: Text(l.invitePictures),
    );
    // Two words on one button do not fit side by side in very large text.
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    return [
      ..._hero(context, s.terms, allEarned: max != null && s.earnedDays >= max),
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: () => ref.read(externalActionsProvider).share(s.text),
        icon: const Icon(Icons.share_outlined, size: 18),
        label: Text(l.inviteShare),
      ),
      const SizedBox(height: 10),
      if (large) ...[
        copy,
        const SizedBox(height: 10),
        pictures,
      ] else
        Row(
          children: [
            Expanded(child: copy),
            const SizedBox(width: 10),
            Expanded(child: pictures),
          ],
        ),
      SectionLabel(
        l.inviteDaysEarned,
        trailing: Text(
          max == null ? '${s.earnedDays}' : l.inviteEarnedOf(s.earnedDays, max),
          style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      if (max != null) _DaysBar(s.earnedDays / max),
      const SizedBox(height: 16),
      const Divider(),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          number(s.joined, l.inviteJoined),
          if (s.terms.questions > 0) ...[
            const SizedBox(width: 16),
            number(s.finished, l.inviteFinished(s.terms.questions)),
          ],
        ],
      ),
      const Divider(),
      const SizedBox(height: 16),
      RowsCard(
        rows: [
          SettingRow(
            icon: Icons.help_outline,
            title: l.inviteHow,
            onTap: () => _showHow(context, s.terms),
          ),
        ],
      ),
    ];
  }
}

/// Ten short pieces, filled from the left.
class _DaysBar extends StatelessWidget {
  const _DaysBar(this.part);
  final double part;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    return Row(
      children: [
        for (var i = 0; i < 10; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (part * 10 - i).clamp(0, 1).toDouble(),
                minHeight: 6,
                color: c.accent,
                backgroundColor: c.hairline,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

Future<void> _showHow(BuildContext context, InviteTerms terms) {
  final l = AppLocalizations.of(context);
  final t = Theme.of(context).textTheme;
  final c = context.ds;
  Widget step(IconData icon, String title, String body) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Row(
      children: [
        Icon(icon, size: 20, color: c.accent),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(body, style: t.bodySmall),
            ],
          ),
        ),
      ],
    ),
  );
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.background,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
        children: [
          Text(l.inviteHow, style: t.titleLarge),
          const SizedBox(height: 4),
          step(Icons.share_outlined, l.inviteHow1, l.inviteHow1Body),
          const Divider(),
          step(
            Icons.login,
            l.inviteHow2,
            terms.questions > 0
                ? l.inviteHow2BodyQuestions(terms.questions)
                : l.inviteHow2Body,
          ),
          const Divider(),
          step(
            Icons.redeem,
            l.inviteHow3,
            l.inviteHow3Body(terms.days, terms.friendDays),
          ),
          const Divider(),
          const SizedBox(height: 14),
          Text(switch (terms.maxDays) {
            final max? => l.inviteRulesMax(max),
            _ => l.inviteRules,
          }, style: t.bodySmall),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
        ],
      ),
    ),
  );
}
