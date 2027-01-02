import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import 'account_actions.dart';

/// A page opened from Profile that is only for a signed-in student. When the student
/// signs out, deletes the account or is signed out by the server, it goes back to Profile.
class SignedInPage extends ConsumerWidget {
  const SignedInPage({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(authControllerProvider, (_, next) {
      if (next is SignedOut) context.go('/profile');
    });
    return child;
  }
}

/// Payment history, sign out and delete account.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.accountTitle)),
      body: PhoneWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            RowsCard(
              rows: [
                SettingRow(
                  icon: Icons.receipt_long_outlined,
                  title: l.paymentHistory,
                  onTap: () => context.open('/payments'),
                ),
                SettingRow(
                  icon: Icons.logout,
                  title: l.signOut,
                  opensPage: false,
                  onTap: () =>
                      ref.read(authControllerProvider.notifier).signOut(),
                ),
                SettingRow(
                  icon: Icons.delete_outline,
                  title: l.deleteAccount,
                  opensPage: false,
                  danger: true,
                  onTap: () => _confirmDelete(context, ref),
                ),
              ],
            ),
          ],
        ),
      ),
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
