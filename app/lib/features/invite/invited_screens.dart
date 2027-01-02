import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/sign_in_screen.dart';
import '../premium/premium_access.dart';
import 'invites.dart';

/// One message in the middle, and the buttons at the bottom.
class _MessagePage extends StatelessWidget {
  const _MessagePage({
    required this.mark,
    required this.title,
    required this.body,
    required this.buttons,
  });
  final Widget mark;
  final String title;
  final String body;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: FillOrScroll(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(),
                  mark,
                  const SizedBox(height: 24),
                  Text(title, style: t.headlineMedium),
                  const SizedBox(height: 10),
                  Text(
                    body,
                    style: t.bodyLarge!.copyWith(
                      color: context.ds.muted,
                      height: 1.5,
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(height: 24),
                  ...buttons,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GiftMark extends StatelessWidget {
  const _GiftMark();

  @override
  Widget build(BuildContext context) => Container(
    width: 64,
    height: 64,
    decoration: BoxDecoration(
      color: context.ds.accentSoft,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Icon(Icons.redeem, size: 30, color: context.ds.accent),
  );
}

/// First page for someone who came with a friend's link and is not signed in.
class InvitedScreen extends ConsumerWidget {
  const InvitedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final terms = ref.watch(inviteTermsProvider);
    return _MessagePage(
      mark: const LogoMark(),
      title: l.invitedTitle,
      body: terms == null
          ? l.signInBody
          : terms.questions > 0
          ? l.invitedBodyQuestions(terms.questions, terms.friendDays)
          : terms.days == terms.friendDays
          ? l.invitedBodySame(terms.days)
          : l.invitedBodyDiffer(terms.friendDays),
      buttons: [
        const GoogleButton(),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: TextButton(
            style: TextButton.styleFrom(foregroundColor: context.ds.muted),
            onPressed: () => leavePage(GoRouter.of(context)),
            child: Text(l.notNow),
          ),
        ),
      ],
    );
  }
}

/// What the link gave: the free days, or why there are none.
class InviteAnswerScreen extends ConsumerWidget {
  const InviteAnswerScreen({super.key, required this.answer});
  final InviteAnswer answer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final until = ref.watch(premiumControllerProvider)?.until;
    final router = GoRouter.of(context);
    final (title, body) = switch (answer.status) {
      'rewarded' => (
        l.inviteRewardTitle(answer.friendDays),
        [
          until == null
              ? l.inviteRewardNow
              : l.inviteRewardUntil(formatDate(until)),
          // Not when the friend has reached the limit.
          if (answer.inviterDays > 0) l.inviteRewardFriend(answer.inviterDays),
        ].join(' '),
      ),
      'own' => (l.inviteOwnTitle, l.inviteOwnBody),
      'same_phone' => (l.inviteOldTitle, l.inviteSamePhoneBody),
      _ => (l.inviteOldTitle, l.inviteOldBody),
    };
    final close = answer.rewarded ? l.inviteStart : l.done;
    void leave() => leavePage(router);
    // Above this page: closing Invite friends comes back here, also before the welcome pages.
    void invite() => router.push('/invite');
    return _MessagePage(
      mark: const _GiftMark(),
      title: title,
      body: body,
      buttons: [
        if (answer.rewarded) ...[
          FilledButton(onPressed: leave, child: Text(close)),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: invite, child: Text(l.inviteMyFriends)),
        ] else ...[
          FilledButton(onPressed: invite, child: Text(l.inviteMyFriends)),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: leave, child: Text(close)),
        ],
      ],
    );
  }
}

/// Once after signing in with the APK, which cannot know the link by itself.
Future<void> showWhoInvitedSheet(BuildContext context, InviteTerms terms) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.ds.background,
      builder: (context) {
        final l = AppLocalizations.of(context);
        final t = Theme.of(context).textTheme;
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            children: [
              Text(l.inviteWhoTitle, style: t.titleLarge),
              const SizedBox(height: 8),
              Text(
                l.inviteWhoBody(terms.friendDays),
                style: t.bodyMedium!.copyWith(
                  color: context.ds.muted,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l.inviteWhoNo),
              ),
            ],
          ),
        );
      },
    );
