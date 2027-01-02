import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../core/external/external_actions.dart';
import '../../core/router/router.dart';
import '../../core/storage/prefs.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import 'invite_pictures_screen.dart';
import 'invites.dart';

class _GiftBox extends StatelessWidget {
  const _GiftBox(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: context.ds.accentSoft,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(icon, size: 20, color: context.ds.accent),
  );
}

/// On Home: the offer to invite friends, until the student closes it for good. An invited
/// student who has questions left to answer sees how many instead.
class InviteHomeCard extends ConsumerStatefulWidget {
  const InviteHomeCard({super.key});

  @override
  ConsumerState<InviteHomeCard> createState() => _InviteHomeCardState();
}

class _InviteHomeCardState extends ConsumerState<InviteHomeCard> {
  static const _closedKey = 'invite_card_closed';

  @override
  Widget build(BuildContext context) {
    final terms = ref.watch(inviteTermsProvider);
    if (terms == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final strong = t.bodyMedium!.copyWith(fontWeight: FontWeight.w600);
    final answered = ref.watch(inviteAnswersProvider);
    if (answered != null && terms.questions > 0) {
      final done = answered.length.clamp(0, terms.questions);
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Hairline(
          key: const Key('invite-waiting'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.inviteWaitingTitle(terms.questions, terms.friendDays),
                style: strong,
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: done / terms.questions,
                  minHeight: 4,
                  color: c.accent,
                  backgroundColor: c.hairline,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l.inviteWaitingCount(done, terms.questions),
                style: t.bodySmall,
              ),
            ],
          ),
        ),
      );
    }
    final prefs = ref.watch(sharedPreferencesProvider);
    if (prefs.getBool(_closedKey) ?? false) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Hairline(
        key: const Key('invite-card'),
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        onTap: () => context.open('/invite'),
        child: Row(
          children: [
            const _GiftBox(Icons.redeem),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.inviteCardTitle, style: strong),
                  Text(
                    terms.days == terms.friendDays
                        ? l.inviteCardSame(terms.days)
                        : l.inviteCardDiffer(terms.days),
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              key: const Key('invite-card-close'),
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              icon: Icon(Icons.close, size: 18, color: c.muted),
              onPressed: () async {
                await prefs.setBool(_closedKey, true);
                if (mounted) setState(() {});
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// On a good result: a picture of it to share, with the student's link.
class ShareResultCard extends ConsumerWidget {
  const ShareResultCard(this.score, {super.key});
  final QuizScore score;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(inviteTermsProvider) == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Hairline(
        key: const Key('share-result'),
        onTap: () => context.open('/invite/pictures', extra: score),
        child: Row(
          children: [
            Icon(Icons.share_outlined, size: 20, color: context.ds.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.challengeTitle,
                    style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(l.challengeBody, style: t.bodySmall),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: context.ds.muted),
          ],
        ),
      ),
    );
  }
}

/// Shares one exam. The link carries the invite of a signed-in student.
class ShareExamButton extends ConsumerWidget {
  const ShareExamButton({
    super.key,
    required this.subjectId,
    required this.examId,
    required this.name,
  });
  final int subjectId;
  final int examId;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(inviteTermsProvider) == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    return SquareIconButton(
      icon: Icons.share_outlined,
      tooltip: l.shareExam,
      onTap: () async {
        final actions = ref.read(externalActionsProvider);
        var link = '${webPage('/e/$subjectId/$examId')}';
        if (ref.read(authControllerProvider) is SignedIn) {
          try {
            // Without an answer soon, the exam is shared without the invite.
            final mine = await ref
                .read(invitesProvider)
                .status()
                .timeout(const Duration(seconds: 4));
            link += '/${Uri.parse(mine.link).pathSegments.last}';
          } catch (_) {}
        }
        await actions.share(l.shareExamText(name, link));
      },
    );
  }
}
