import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/api_client.dart';
import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import 'payments.dart';
import 'premium_access.dart';

enum _Phase { form, paying, success }

/// Plans, wallet number and the WaafiPay button.
class PremiumScreen extends ConsumerStatefulWidget {
  const PremiumScreen({super.key});

  @override
  ConsumerState<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends ConsumerState<PremiumScreen> {
  final _phone = TextEditingController();
  var _plan = PremiumPlan.yearly;
  var _phase = _Phase.form;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  /// Which step of buying was reached. Only the plan, never the wallet number.
  void _count(String step) =>
      ref.read(analyticsProvider).event(step, {'plan': _plan.name});

  void _paid() {
    _count('premium_paid');
    setState(() => _phase = _Phase.success);
  }

  Future<void> _pay(AppLocalizations l) async {
    if (ref.read(authControllerProvider) is! SignedIn) {
      context.open('/sign-in');
      return;
    }
    final phone = normalizeWalletNumber(_phone.text);
    if (phone == null) {
      setState(() => _error = l.walletNumberInvalid);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _phase = _Phase.paying;
      _error = null;
    });
    _count('premium_pay_start');
    final config = ref.read(configProvider).value ?? AppConfig.fallback;
    final plan = _shownPlan(config);
    try {
      final r = await ref
          .read(paymentsRepositoryProvider)
          .pay(plan, phone, config.priceFor(plan.months) ?? config.priceYearly);
      if (!mounted) return;
      switch (r) {
        case PayApproved():
          HapticFeedback.mediumImpact();
          _paid();
        case PayNoAnswer():
          _count('premium_pay_failed');
          setState(() {
            _phase = _Phase.form;
            _error = l.payNotCompleted;
          });
        case PayFailed(:final message):
          _count('premium_pay_failed');
          setState(() {
            _phase = _Phase.form;
            _error = message ?? l.payFailedGeneric;
          });
      }
    } on ApiException catch (e) {
      if (e.code == 'price_changed') {
        // Shown before the words that point to it.
        await ref.read(configProvider.notifier).revalidate();
      }
      if (!mounted) return;
      _count('premium_pay_failed');
      setState(() {
        _phase = _Phase.form;
        _error = switch (e.code) {
          'payment_in_progress' => l.paymentInProgress,
          'too_many_payments' => l.tooManyPayments,
          'price_changed' => l.priceChanged,
          'premium_full' => l.premiumFull,
          _ => l.payFailedGeneric,
        };
      });
    }
  }

  /// The admin can stop selling the picked plan while the page is open.
  PremiumPlan _shownPlan(AppConfig config) =>
      config.priceFor(_plan.months) == null ? PremiumPlan.yearly : _plan;

  Future<void> _restore(AppLocalizations l) async {
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(premiumControllerProvider.notifier).refresh();
    if (!mounted) return;
    if (!ref.read(premiumActiveProvider)) {
      messenger.showSnackBar(SnackBar(content: Text(l.restoreNone)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final config = ref.watch(configProvider).value ?? AppConfig.fallback;
    final signedIn = ref.watch(authControllerProvider) is SignedIn;
    return Scaffold(
      key: const Key('premium-screen'),
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
                child: Row(
                  children: [
                    SquareIconButton(
                      icon: Icons.close,
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonLabel,
                      onTap: () => context.canPop()
                          ? context.pop()
                          : context.go('/home'),
                    ),
                    const Spacer(),
                    if (signedIn && _phase == _Phase.form)
                      TextButton(
                        onPressed: () => _restore(l),
                        child: Text(l.restore),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: switch (_phase) {
                  _Phase.success => _Done(
                    onDone: () =>
                        context.canPop() ? context.pop() : context.go('/home'),
                  ),
                  _ => _form(context, l, config, signedIn),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _form(
    BuildContext context,
    AppLocalizations l,
    AppConfig config,
    bool signedIn,
  ) {
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final monthly = double.tryParse(config.priceMonthly) ?? 1;
    double priceOf(PremiumPlan p) =>
        double.tryParse(config.priceFor(p.months) ?? '') ?? 0;
    final plan = _shownPlan(config);
    final price = formatUsd(priceOf(plan));
    final status = ref.watch(premiumControllerProvider);
    final active = ref.watch(premiumActiveProvider);
    final paying = _phase == _Phase.paying;
    // The admin paused buying. A payment already started still finishes.
    final paused = !ref.watch(featuresProvider).premiumPurchase && !paying;
    final benefits = [l.premiumBenefit1, l.premiumBenefit2, l.premiumBenefit3];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      children: [
        Text(
          l.premiumKicker,
          style: t.labelMedium!.copyWith(
            color: c.muted,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l.premiumHeadline,
          style: t.headlineMedium!.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
            height: 1.15,
          ),
        ),
        if (active && status?.until != null) ...[
          const SizedBox(height: 10),
          Text(
            l.premiumEnds(formatDate(status!.until!)),
            style: t.bodyMedium!.copyWith(
              color: c.accent,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(l.premiumAddTime, style: t.bodyMedium!.copyWith(color: c.muted)),
        ],
        const SizedBox(height: 16),
        for (final b in benefits) ...[
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Icon(Icons.check, size: 18, color: c.accent),
                const SizedBox(width: 14),
                Expanded(child: Text(b, style: t.bodyLarge)),
              ],
            ),
          ),
        ],
        if (paused) ...[
          const SizedBox(height: 20),
          Hairline(
            key: const Key('purchases-paused'),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.pause_circle_outline, size: 18, color: c.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.purchasesPausedTitle,
                        style: t.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(l.purchasesPausedBody, style: t.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: 16),
          for (final (i, p)
              in PremiumPlan.values
                  .where((p) => config.priceFor(p.months) != null)
                  .indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            _PlanCard(
              selected: plan == p,
              title: switch (p) {
                PremiumPlan.yearly => l.planYearly,
                PremiumPlan.season => l.planSeason,
                PremiumPlan.monthly => l.planMonthly,
              },
              sub: switch (p) {
                PremiumPlan.yearly => l.planYearlySub,
                PremiumPlan.season => l.planSeasonSub,
                PremiumPlan.monthly => l.planMonthlySub,
              },
              badge: switch (monthly > 0
                  ? ((1 - priceOf(p) / (monthly * p.months)) * 100).round()
                  : 0) {
                final save when save > 0 => l.planSave(save),
                _ => null,
              },
              price: formatUsd(priceOf(p)),
              onTap: paying ? null : () => setState(() => _plan = p),
            ),
          ],
          if (signedIn) ...[
            const SizedBox(height: 20),
            Text(l.walletNumber, style: t.labelLarge!.copyWith(color: c.muted)),
            const SizedBox(height: 8),
            TextField(
              key: const Key('wallet-number'),
              controller: _phone,
              enabled: !paying,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                TextInputFormatter.withFunction(
                  (_, now) => now.copyWith(text: westernDigits(now.text)),
                ),
                FilteringTextInputFormatter.allow(RegExp(r'[\d ]')),
                // Room for a pasted "00252 61 234 5678": cutting it made it a wrong number.
                LengthLimitingTextInputFormatter(20),
              ],
              style: t.titleMedium,
              decoration: InputDecoration(
                hintText: l.walletNumberHint,
                prefixIcon: Padding(
                  padding: const EdgeInsets.only(left: 16, right: 12),
                  child: Text(
                    '+252',
                    style: t.titleMedium!.copyWith(color: c.muted),
                  ),
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 0,
                  minHeight: 0,
                ),
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: t.bodyMedium!.copyWith(color: c.danger)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: paying ? null : () => _pay(l),
            child: paying
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.muted,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          l.payWaiting,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                : Text(signedIn ? l.payWith(price) : l.signInToPay),
          ),
          const SizedBox(height: 12),
          Text(
            l.payFooter,
            textAlign: TextAlign.center,
            style: t.bodySmall!.copyWith(color: c.muted),
          ),
        ],
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.selected,
    required this.title,
    required this.sub,
    required this.price,
    required this.onTap,
    this.badge,
  });
  final bool selected;
  final String title;
  final String sub;
  final String price;
  final String? badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap?.call();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? c.text : c.hairline,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: selected ? c.text : c.muted,
                size: 22,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Text(
                          title,
                          style: t.titleMedium!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (badge != null)
                          Text(
                            badge!,
                            style: t.labelMedium!.copyWith(
                              color: c.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(sub, style: t.bodySmall!.copyWith(color: c.muted)),
                  ],
                ),
              ),
              Text(
                price,
                style: t.titleLarge!.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Done extends ConsumerWidget {
  const _Done({required this.onDone});
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final until = ref.watch(premiumControllerProvider)?.until;
    return _Message(
      icon: Icons.check_circle_outline,
      title: l.paySuccessTitle,
      body: until == null ? null : l.premiumEnds(formatDate(until)),
      button: l.done,
      onPressed: onDone,
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.button,
    required this.onPressed,
    this.body,
  });
  final IconData icon;
  final String title;
  final String? body;
  final String button;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    return FillOrScroll(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Spacer(),
            Icon(icon, size: 40, color: c.accent),
            const SizedBox(height: 16),
            Text(
              title,
              style: t.headlineSmall!.copyWith(fontWeight: FontWeight.w700),
            ),
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(
                body!,
                style: t.bodyLarge!.copyWith(color: c.muted, height: 1.4),
              ),
            ],
            const Spacer(),
            FilledButton(onPressed: onPressed, child: Text(button)),
          ],
        ),
      ),
    );
  }
}
