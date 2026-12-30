import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/app_info.dart';
import '../../core/content/content_repository.dart';
import '../../core/external/external_actions.dart';
import '../../core/content/models.dart';
import '../../core/router/router.dart';
import '../../core/settings/theme_mode.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/sign_in_screen.dart';
import '../grade/grade_picker.dart';
import '../notifications/notification_settings_section.dart';
import '../premium/premium_access.dart';
import '../progress/progress_models.dart';
import '../progress/progress_repository.dart';
import '../progress/progress_widgets.dart';
import '../region/region_controller.dart';
import '../region/region_sheet.dart';
import 'account_actions.dart';
import '../shell/app_shell.dart';
import '../../core/widgets/format.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final auth = ref.watch(authControllerProvider);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final f = ref.watch(featuresProvider);
    return SafeArea(
      child: PhoneWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            if (auth is SignedIn) ...[
              const SizedBox(height: 24),
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: c.surface,
                    child: Text(
                      auth.user.initials,
                      style: t.titleSmall!.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          auth.user.name,
                          // Already big: larger still would split a long name.
                          textScaler: MediaQuery.textScalerOf(context)
                              .clamp(maxScaleFactor: 1.5),
                          style: t.titleLarge!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(auth.user.email, style: t.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(),
              if (f.premiumPurchase || ref.watch(premiumActiveProvider)) ...[
                const PremiumRow(),
                const Divider(),
              ],
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.paymentHistory),
                trailing: Icon(Icons.chevron_right, color: c.muted),
                onTap: () => context.open('/payments'),
              ),
              const Divider(),
              if (f.streaks) ...[
                SectionLabel(l.badgesLabel),
                BadgeRow(
                  badges: (ref.watch(streakProvider) ?? Streak.empty).badges,
                ),
              ],
              const NotificationSettingsSection(),
            ] else ...[
              PageTitle(l.profileTitle),
              Text(l.signInBody, style: t.bodyMedium!.copyWith(color: c.muted)),
              const SizedBox(height: 16),
              const GoogleButton(),
            ],
            const _GradeRow(),
            const _RegionRow(),
            SectionLabel(l.appearance),
            const ThemePicker(),
            const HelpLinks(),
            if (auth is SignedIn) ...[
              const SizedBox(height: 16),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.signOut),
                onTap: () =>
                    ref.read(authControllerProvider.notifier).signOut(),
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.deleteAccount, style: TextStyle(color: c.danger)),
                onTap: () => _confirmDelete(context, ref),
              ),
            ],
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

/// "Grade  ·  Grade 9". Hidden while there is only one grade.
class _GradeRow extends ConsumerWidget {
  const _GradeRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(visibleCatalogProvider).value;
    if (catalog == null || catalog.grades.length < 2) return const SizedBox();
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(l.gradeLabel),
        ListTile(
          key: const Key('grade-row'),
          contentPadding: EdgeInsets.zero,
          title: Text(catalog.needsGrade ? l.gradePick : catalog.grade!.name),
          trailing: Icon(Icons.chevron_right, color: context.ds.muted),
          onTap: () => showGradeSheet(context),
        ),
      ],
    );
  }
}

/// "Region  ·  Banaadir".
class _RegionRow extends ConsumerWidget {
  const _RegionRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(l.regionLabel),
        ListTile(
          key: const Key('region-row'),
          contentPadding: EdgeInsets.zero,
          title: Text(regions[ref.watch(regionChoiceProvider)] ?? l.regionPick),
          trailing: Icon(Icons.chevron_right, color: context.ds.muted),
          onTap: () => showRegionSheet(context),
        ),
      ],
    );
  }
}

Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.deleteAccountTitle),
      content: Text(l.deleteAccountBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: TextButton.styleFrom(foregroundColor: ctx.ds.danger),
          child: Text(l.deleteAccountConfirm),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await deleteAccount(ref);
  } on ApiException {
    messenger.showSnackBar(SnackBar(content: Text(l.deleteAccountFailed)));
  }
}

/// Support, share, rating and the legal pages.
class HelpLinks extends ConsumerWidget {
  const HelpLinks({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final ext = ref.read(externalActionsProvider);
    final config = ref.watch(configProvider).value ?? AppConfig.fallback;
    final wa = config.supportWhatsapp?.replaceAll(RegExp(r'\D'), '') ?? '';
    final email = config.supportEmail?.trim() ?? '';
    Widget row(String text, IconData icon, VoidCallback onTap) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, size: 20, color: c.muted),
      title: Text(text),
      onTap: onTap,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(l.helpSection),
        if (wa.isNotEmpty)
          row(
            l.supportWhatsapp,
            Icons.chat_outlined,
            () => ext.openUrl(Uri.parse('https://wa.me/$wa')),
          ),
        if (email.isNotEmpty)
          row(
            l.supportEmail,
            Icons.mail_outline,
            () => ext.openUrl(
              Uri(
                scheme: 'mailto',
                path: email,
                query: 'subject=${Uri.encodeComponent('Dugsi Sare')}',
              ),
            ),
          ),
        if (ref.watch(featuresProvider).shareApp)
          row(
            l.shareApp,
            Icons.share_outlined,
            () => ext.share(l.shareText(playStoreUrl.toString())),
          ),
        row(l.rateApp, Icons.star_outline, () => ext.openUrl(playStoreUrl)),
        row(
          l.privacyPolicy,
          Icons.shield_outlined,
          () => context.open(
            '/web',
            extra: (url: webPage('/privacy'), title: l.privacyPolicy),
          ),
        ),
        row(
          l.termsOfUse,
          Icons.description_outlined,
          () => context.open(
            '/web',
            extra: (url: webPage('/terms'), title: l.termsOfUse),
          ),
        ),
      ],
    );
  }
}

/// System / Light / Dark segmented control.
class ThemePicker extends ConsumerWidget {
  const ThemePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final mode = ref.watch(themeModeProvider);
    final c = context.ds;
    final items = [
      (ThemeMode.system, l.themeSystem),
      (ThemeMode.light, l.themeLight),
      (ThemeMode.dark, l.themeDark),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.hairline),
      ),
      child: Row(
        children: [
          for (final (m, label) in items)
            Expanded(
              child: Semantics(
                button: true,
                selected: m == mode,
                child: GestureDetector(
                  onTap: () => ref.read(themeModeProvider.notifier).set(m),
                  child: Container(
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: m == mode ? c.background : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                      border: m == mode ? Border.all(color: c.hairline) : null,
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: m == mode
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: m == mode ? c.text : c.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Premium · Ends 14 Dec 2027", or an offer to get Premium.
class PremiumRow extends ConsumerWidget {
  const PremiumRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final active = ref.watch(premiumActiveProvider);
    final until = ref.watch(premiumControllerProvider)?.until;
    final config = ref.watch(configProvider).value ?? AppConfig.fallback;
    String usd(String v) => formatUsd(double.tryParse(v) ?? 0);
    return ListTile(
      key: const Key('premium-row'),
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        active ? Icons.workspace_premium : Icons.workspace_premium_outlined,
        color: c.accent,
      ),
      title: Text(
        active ? l.premiumActive : l.getPremium,
        style: t.titleMedium!.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        active && until != null
            ? l.premiumEnds(formatDate(until))
            : l.getPremiumSub(
                usd(config.priceMonthly),
                usd(config.priceYearly),
              ),
        style: t.bodySmall!.copyWith(color: c.muted),
      ),
      trailing: Icon(Icons.chevron_right, color: c.muted),
      onTap: () => context.open('/premium'),
    );
  }
}
