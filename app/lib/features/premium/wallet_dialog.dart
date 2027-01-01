import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/gen/app_localizations.dart';
import 'payments.dart';

/// Asks which number pays. Returns the 9-digit number, or null when the student
/// changed their mind. [controller] belongs to the page, so the number is still
/// there when the dialog opens again.
Future<String?> askWalletNumber(
  BuildContext context, {
  required TextEditingController controller,
  required String price,
}) => showDialog<String>(
  context: context,
  builder: (_) => _WalletDialog(controller: controller, price: price),
);

class _WalletDialog extends StatefulWidget {
  const _WalletDialog({required this.controller, required this.price});
  final TextEditingController controller;
  final String price;

  @override
  State<_WalletDialog> createState() => _WalletDialogState();
}

class _WalletDialogState extends State<_WalletDialog> {
  var _wrong = false;

  void _pay() {
    final number = normalizeWalletNumber(widget.controller.text);
    if (number == null) {
      setState(() => _wrong = true);
      return;
    }
    Navigator.pop(context, number);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final complete = normalizeWalletNumber(widget.controller.text) != null;
    return AlertDialog(
      key: const Key('wallet-dialog'),
      scrollable: true, // small phones, with the keyboard open
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        l.walletDialogTitle,
        style: t.titleLarge!.copyWith(fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.walletDialogBody,
              style: t.bodyMedium!.copyWith(color: c.muted),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('wallet-number'),
              controller: widget.controller,
              // With the number already there, one more tap pays: no keyboard needed.
              autofocus: !complete,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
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
                hintStyle: t.titleMedium!.copyWith(color: c.muted),
                errorText: _wrong ? l.walletNumberInvalid : null,
                errorMaxLines: 4,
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
                suffixIcon: complete
                    ? Icon(
                        Icons.check_circle,
                        key: const Key('wallet-number-ok'),
                        size: 20,
                        color: c.accent,
                      )
                    : null,
              ),
              onChanged: (_) => setState(() => _wrong = false),
              onSubmitted: (_) => _pay(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const Key('wallet-pay'),
          style: FilledButton.styleFrom(minimumSize: const Size(112, 46)),
          onPressed: _pay,
          child: Text(l.payNow(widget.price)),
        ),
      ],
    );
  }
}
