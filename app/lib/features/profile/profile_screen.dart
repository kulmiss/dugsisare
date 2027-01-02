import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/router/router.dart';
import '../../core/settings/theme_mode.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/choice_list.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/auth_models.dart';
import '../auth/sign_in_screen.dart';
import '../grade/grade_picker.dart';
import '../invite/invites.dart';
import '../notifications/notification_settings.dart';
import '../premium/premium_access.dart';
import '../progress/badge_widgets.dart';
import '../progress/progress_repository.dart';
import '../region/region_controller.dart';
import '../region/region_sheet.dart';
import '../shell/app_shell.dart';

/// A card for the student, and one short list. Each row shows its setting; a tap opens it.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final auth = ref.watch(authControllerProvider);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final f = ref.watch(featuresProvider);
    final badges = ref.watch(gradeProgressProvider)?.badges;
    final catalog = ref.watch(visibleCatalogProvider).value;
    return SafeArea(
      child: PhoneWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            PageTitle(l.profileTitle),
            const SizedBox(height: 8),
            if (auth is SignedIn)
              _StudentCard(user: auth.user)
            else
              const _SignInCard(),
            const SizedBox(height: 16),
            RowsCard(
              rows: [
                if (ref.watch(inviteTermsProvider) != null)
                  SettingRow(
                    key: const Key('invite-row'),
                    icon: Icons.redeem,
                    title: l.inviteTitle,
                    value: l.inviteRowValue,
                    onTap: () => context.open('/invite'),
                  ),
                if (auth is SignedIn) ...[
                  if (f.streaks && badges != null)
                    SettingRow(
                      key: const Key('badges-row'),
                      icon: Icons.military_tech_outlined,
                      title: l.badgesTitle,
                      value: l.badgeProgress(
                        formatCount(badges.earned),
                        formatCount(badges.total),
                      ),
                      onTap: () => context.open('/badges'),
                    ),
                  // Hidden while the admin has every type switched off.
                  if (f.anyNotification)
                    SettingRow(
                      key: const Key('notifications-row'),
                      icon: Icons.notifications_outlined,
                      title: l.notifications,
                      value: _notificationsText(
                        l,
                        f,
                        ref.watch(notificationSettingsProvider),
                      ),
                      onTap: () => context.open('/notifications/settings'),
                    ),
                ],
                // Hidden while there is only one grade.
                if (catalog != null && catalog.grades.length > 1)
                  SettingRow(
                    key: const Key('grade-row'),
                    icon: Icons.school_outlined,
                    title: l.gradeLabel,
                    value: catalog.needsGrade
                        ? l.gradePick
                        : catalog.grade!.name,
                    onTap: () => showGradeSheet(context),
                  ),
                SettingRow(
                  key: const Key('region-row'),
                  icon: Icons.place_outlined,
                  title: l.regionLabel,
                  value:
                      regions[ref.watch(regionChoiceProvider)] ?? l.regionPick,
                  onTap: () => showRegionSheet(context),
                ),
                SettingRow(
                  key: const Key('theme-row'),
                  icon: Icons.contrast,
                  title: l.themeLabel,
                  value: _themeText(l, ref.watch(themeModeProvider)),
                  onTap: () => showThemeSheet(context),
                ),
                SettingRow(
                  key: const Key('help-row'),
                  icon: Icons.help_outline,
                  title: l.helpTitle,
                  onTap: () => context.open('/help'),
                ),
                if (auth is SignedIn)
                  SettingRow(
                    key: const Key('account-row'),
                    icon: Icons.person_outline,
                    title: l.accountTitle,
                    onTap: () => context.open('/account'),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            if (ref.watch(appVersionProvider) case final v when v.isNotEmpty)
              Center(
                child: Text(
                  l.appVersion(v),
                  style: t.bodySmall!.copyWith(color: c.muted),
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

/// "On", "Off" or "3 of 4 on", counting only the types the admin has not switched off.
String _notificationsText(
  AppLocalizations l,
  AppFeatures f,
  NotificationSettings s,
) {
  final types = [
    if (f.notifyNewContent) s.newContent,
    if (f.notifyNewQuizzes) s.newQuizzes,
    if (f.notifyDailyReminder) s.dailyReminder,
    if (f.notifyStreak && f.streaks) s.streak,
  ];
  final on = types.where((v) => v).length;
  if (on == 0) return l.settingOff;
  return on == types.length
      ? l.settingOn
      : l.notificationsSomeOn(on, types.length);
}

String _themeText(AppLocalizations l, ThemeMode mode) => switch (mode) {
  ThemeMode.system => l.themeSystem,
  ThemeMode.light => l.themeLight,
  ThemeMode.dark => l.themeDark,
};

/// The round picture of the student, with the initials until it is there or offline.
class _Avatar extends StatelessWidget {
  const _Avatar({this.photo, required this.child});
  final String? photo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final url = photo ?? '';
    return CircleAvatar(
      radius: 30,
      backgroundColor: context.ds.accentSoft,
      foregroundImage: url.isEmpty ? null : NetworkImage(url),
      onForegroundImageError: url.isEmpty ? null : (_, _) {},
      child: child,
    );
  }
}

/// Who is signed in, which opens Account, and the plan, which opens Premium.
class _StudentCard extends ConsumerWidget {
  const _StudentCard({required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final showPlan =
        ref.watch(featuresProvider).premiumPurchase ||
        ref.watch(premiumActiveProvider);
    return RowsCard(
      key: const Key('student-card'),
      indent: 0,
      rows: [
        MergeSemantics(
          child: Semantics(
            button: true,
            child: InkWell(
              key: const Key('student-card-account'),
              onTap: () => context.open('/account'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 12, 18),
                child: Row(
                  children: [
                    _Avatar(
                      photo: user.avatarUrl,
                      child: Text(
                        user.initials,
                        style: t.titleLarge!.copyWith(
                          fontWeight: FontWeight.w600,
                          color: c.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.name,
                            // Already big: larger still would split a long name.
                            textScaler: MediaQuery.textScalerOf(context)
                                .clamp(maxScaleFactor: 1.2),
                            style: t.titleLarge!.copyWith(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(user.email, style: t.bodySmall),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 20, color: c.muted),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (showPlan) const _PlanRow(),
      ],
    );
  }
}

/// "Premium · Ends 14 Dec 2027", or "Free plan · Get Premium".
class _PlanRow extends ConsumerWidget {
  const _PlanRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final active = ref.watch(premiumActiveProvider);
    final until = ref.watch(premiumControllerProvider)?.until;
    return Material(
      color: context.ds.accentSoft,
      child: SettingRow(
        key: const Key('premium-row'),
        icon: active
            ? Icons.workspace_premium
            : Icons.workspace_premium_outlined,
        accent: true,
        title: active ? l.premiumActive : l.freePlan,
        value: !active
            ? l.getPremium
            : until == null
            ? null
            : l.premiumEnds(formatDate(until)),
        onTap: () => context.open('/premium'),
      ),
    );
  }
}

/// The same card before sign-in: what it is for, and the Google button.
class _SignInCard extends StatelessWidget {
  const _SignInCard();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    return Hairline(
      key: const Key('sign-in-card'),
      child: Column(
        children: [
          Row(
            children: [
              _Avatar(
                child: Icon(Icons.person_outline, size: 28, color: c.accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.notSignedIn, style: t.titleMedium),
                    const SizedBox(height: 2),
                    Text(l.signInBody, style: t.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const GoogleButton(),
        ],
      ),
    );
  }
}

/// System, Light or Dark in a sheet, the current one ticked.
Future<void> showThemeSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.ds.background,
  builder: (_) => const _ThemeSheet(),
);

class _ThemeSheet extends ConsumerWidget {
  const _ThemeSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final picked = ref.watch(themeModeProvider);
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
        children: [
          Text(l.themeLabel, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final mode in ThemeMode.values)
            ChoiceRow(
              key: Key('theme-option-${mode.name}'),
              label: _themeText(l, mode),
              selected: mode == picked,
              onTap: () {
                ref.read(themeModeProvider.notifier).set(mode);
                Navigator.of(context).pop();
              },
            ),
        ],
      ),
    );
  }
}
