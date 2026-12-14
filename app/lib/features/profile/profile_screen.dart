import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_router/go_router.dart';

import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/settings/theme_mode.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/sign_in_screen.dart';
import '../premium/premium_access.dart';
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
              const PremiumRow(),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.paymentHistory),
                trailing: Icon(Icons.chevron_right, color: c.muted),
                onTap: () => context.push('/payments'),
              ),
              const Divider(),
            ] else ...[
              PageTitle(l.profileTitle),
              Text(l.signInBody, style: t.bodyMedium!.copyWith(color: c.muted)),
              const SizedBox(height: 16),
              const GoogleButton(),
            ],
            SectionLabel(l.appearance),
            const ThemePicker(),
            if (auth is SignedIn) ...[
              const SizedBox(height: 16),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.signOut),
                onTap: () =>
                    ref.read(authControllerProvider.notifier).signOut(),
              ),
            ],
          ],
        ),
      ),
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
                      fontWeight: m == mode ? FontWeight.w600 : FontWeight.w500,
                      color: m == mode ? c.text : c.muted,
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
      onTap: () => context.push('/premium'),
    );
  }
}
