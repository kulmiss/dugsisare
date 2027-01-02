import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/content/content_repository.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import '../invite/invites.dart';
import '../premium/premium_access.dart';
import 'auth_controller.dart';
import 'google_auth.dart';

/// Full Google sign-in page. Closes itself when sign-in works.
class SignInScreen extends ConsumerWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final nav = Navigator.of(context);
    final page = ModalRoute.of(context);
    final points = [
      (l.signInPoint1, l.signInPoint1Sub),
      (l.signInPoint2, l.signInPoint2Sub),
      (l.signInPoint3, l.signInPoint3Sub),
    ];
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: FillOrScroll(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const LogoMark(size: 28),
                      const SizedBox(width: 10),
                      Text(
                        l.appName,
                        style: t.titleSmall!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      if (Navigator.of(context).canPop())
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          tooltip: MaterialLocalizations.of(context)
                              .closeButtonTooltip,
                          icon: const Icon(Icons.close),
                        ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    l.signInHeadline,
                    style: t.headlineLarge!.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.8,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l.signInBody,
                    style: t.bodyMedium!.copyWith(color: c.muted, height: 1.5),
                  ),
                  const SizedBox(height: 28),
                  for (final (i, p) in points.indexed) ...[
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: MediaQuery.textScalerOf(context).scale(32),
                            child: Text('0${i + 1}', style: t.bodySmall),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.$1,
                                  style: t.bodyMedium!.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(p.$2, style: t.bodySmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Divider(),
                  const Spacer(flex: 2),
                  GoogleButton(
                    onSignedIn: () {
                      // Left already with the back button: nothing more to close.
                      if ((page?.isCurrent ?? false) && nav.canPop()) {
                        nav.pop(true);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      l.signInLegal,
                      style: t.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Continue with Google" button with its own busy state.
/// It stays on its page after sign-in: a quiz or a file that asked for sign-in opens then.
/// A page that should close passes [onSignedIn].
class GoogleButton extends ConsumerStatefulWidget {
  const GoogleButton({super.key, this.onSignedIn});
  final VoidCallback? onSignedIn;

  @override
  ConsumerState<GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends ConsumerState<GoogleButton> {
  bool _busy = false;

  Future<void> _go() async {
    HapticFeedback.lightImpact();
    setState(() => _busy = true);
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Signing in removes this button from the screen, and "ref" stops working then.
    // The container lives as long as the app.
    final app = ProviderScope.containerOf(context, listen: false);
    try {
      await app.read(authControllerProvider.notifier).signInWithGoogle();
      widget.onSignedIn?.call();
      // Came with a friend's link: the free days come before any offer.
      if (await app.read(invitesProvider).afterSignIn()) return;
      // Show the Premium offer once after sign-in, unless they already have it.
      await app.read(premiumControllerProvider.notifier).refresh();
      final router = app.read(routerProvider);
      final open = router.routerDelegate.currentConfiguration.matches;
      final alreadyThere =
          open.isNotEmpty && open.last.matchedLocation == '/premium';
      if (!alreadyThere &&
          !app.read(premiumActiveProvider) &&
          app.read(featuresProvider).premiumPurchase) {
        unawaited(router.push('/premium'));
      }
    } on GoogleAuthException catch (e) {
      if (!e.cancelled) {
        messenger.showSnackBar(SnackBar(content: Text(l.signInFailed)));
      }
    } on ApiException catch (e) {
      final text = switch (e.code) {
        'banned' => l.signInBlocked,
        'account_conflict' => l.signInConflict,
        _ => l.signInFailed,
      };
      messenger.showSnackBar(SnackBar(content: Text(text)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l.signInFailed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return OutlinedButton(
      onPressed: _busy ? null : _go,
      style: OutlinedButton.styleFrom(backgroundColor: context.ds.surface),
      child: _busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: context.ds.text, width: 1.2),
                  ),
                  child: const Text(
                    'G',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(child: Text(l.continueWithGoogle)),
              ],
            ),
    );
  }
}
