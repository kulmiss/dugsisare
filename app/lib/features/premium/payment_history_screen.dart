import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/format.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/gen/app_localizations.dart';
import 'payments.dart';

String paymentStatusLabel(AppLocalizations l, Payment p) => switch (p.status) {
  'approved' || 'manual' => l.statusPaid,
  'pending' => l.statusPending,
  'expired' => l.statusExpired,
  _ => l.statusFailed,
};

String planLabel(AppLocalizations l, String plan) => switch (plan) {
  'yearly' => l.planYearly,
  'season' => l.planSeason,
  'manual' => l.planGift, // Premium given by the admin, not bought
  _ => l.planMonthly,
};

/// Every payment this account made, newest first.
class PaymentHistoryScreen extends ConsumerWidget {
  const PaymentHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final history = ref.watch(paymentHistoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.paymentHistory)),
      body: PhoneWidth(
        child: history.when(
          loading: () => const SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: SkeletonRows(lead: false),
          ),
          error: (e, _) => LoadError(
            message: l.couldNotLoad,
            retryLabel: l.tryAgain,
            onRetry: () => ref.invalidate(paymentHistoryProvider),
          ),
          data: (items) => items.isEmpty
              ? EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: l.noPayments,
                  body: l.noPaymentsBody,
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (context, i) {
                    final p = items[i];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${l.premiumActive}, ${planLabel(l, p.plan).toLowerCase()}',
                      ),
                      subtitle: Text(
                        '${formatDate(p.createdAt)} · ${formatUsd(double.parse(p.amount))}',
                        style: t.bodySmall!.copyWith(color: c.muted),
                      ),
                      trailing: Text(
                        paymentStatusLabel(l, p),
                        style: t.labelLarge!.copyWith(
                          color: p.isPaid
                              ? c.accent
                              : p.isPending
                              ? c.muted
                              : c.danger,
                        ),
                      ),
                      onTap: () => context.open('/payments/${p.id}', extra: p),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

/// One receipt: what was paid, when, and the WaafiPay reference.
class ReceiptScreen extends StatelessWidget {
  const ReceiptScreen({super.key, required this.payment});
  final Payment payment;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final p = payment;
    final rows = <(String, String)>[
      (l.receiptStatus, paymentStatusLabel(l, p)),
      (l.receiptPlan, planLabel(l, p.plan)),
      (l.receiptAmount, '${formatUsd(double.parse(p.amount))} ${p.currency}'),
      (l.receiptDate, formatDate(p.paidAt ?? p.createdAt)),
      if (p.periodStart != null && p.periodEnd != null)
        (
          l.receiptPeriod,
          l.receiptPeriodValue(
            formatDate(p.periodStart!),
            formatDate(p.periodEnd!),
          ),
        ),
      if (p.phone.isNotEmpty) (l.receiptWallet, p.phone),
      (l.receiptReference, p.referenceId),
      if (p.transactionId != null) (l.receiptTransaction, p.transactionId!),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.receiptTitle)),
      body: PhoneWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            for (final (label, value) in rows) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: t.bodyMedium!.copyWith(color: c.muted),
                      ),
                    ),
                    Expanded(
                      child: SelectableText(
                        value,
                        textAlign: TextAlign.end,
                        style: t.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(),
            ],
          ],
        ),
      ),
    );
  }
}
