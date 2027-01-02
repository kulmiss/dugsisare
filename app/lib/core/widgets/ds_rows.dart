import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Hairline-bordered surface with no shadow.
class Hairline extends StatelessWidget {
  const Hairline({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.hairline),
      ),
      child: child,
    );
    return onTap == null
        ? box
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: box,
          );
  }
}

/// Small square on the left of a row: "EXAM / 2024" or an icon.
class LeadBox extends StatelessWidget {
  const LeadBox({
    super.key,
    this.top,
    this.bottom,
    this.icon,
    this.accentBar = false,
  });
  final String? top;
  final String? bottom;
  final IconData? icon;
  final bool accentBar;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final box = Container(
      width: 44,
      height: 48,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.hairline),
      ),
      padding: const EdgeInsets.all(5),
      child: icon != null
          ? Icon(icon, size: 18, color: c.muted)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Fixed-size box: these two short words do not grow with the phone's text size.
                Text(
                  top ?? '',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 7,
                    letterSpacing: 0.6,
                    color: c.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  bottom ?? '',
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
    );
    if (!accentBar) return box;
    // The bar is drawn on top: Flutter cannot paint a rounded border with two colours.
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(
        children: [
          box,
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 2,
            child: ColoredBox(color: c.accent),
          ),
        ],
      ),
    );
  }
}

/// Uppercase small tag like "NEW".
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: c.accent,
        ),
      ),
    );
  }
}

/// Text tabs with a thin underline, like the design.
class TextTabs extends StatelessWidget {
  const TextTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairline)),
      ),
      // Scrolls sideways when large text makes the tabs wider than the phone.
      child: SizedBox(
        width: double.infinity,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (i, label) in labels.indexed)
                Semantics(
                  button: true,
                  selected: i == index,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(i),
                    child: Container(
                      padding: const EdgeInsets.only(
                        top: 10,
                        bottom: 10,
                        right: 20,
                      ),
                      child: IntrinsicWidth(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: i == index
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: i == index ? c.text : c.muted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              height: 1.5,
                              color: i == index ? c.text : Colors.transparent,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Square icon button with a hairline border (back, close).
class SquareIconButton extends StatelessWidget {
  const SquareIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
  });
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final words = MaterialLocalizations.of(context);
    return Semantics(
      container: true,
      button: true,
      label:
          tooltip ??
          (icon == Icons.close
              ? words.closeButtonTooltip
              : words.backButtonTooltip),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.hairline),
            color: c.surface,
          ),
          child: Icon(icon, size: 18, color: c.text),
        ),
      ),
    );
  }
}

/// Retry view for a failed first load.
class LoadError extends StatelessWidget {
  const LoadError({
    super.key,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });
  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.wifi_off_outlined, color: context.ds.muted),
        const SizedBox(height: 12),
        Text(message, style: TextStyle(color: context.ds.muted)),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: Text(retryLabel)),
      ],
    ),
  );
}

/// Tappable rows in one card, with a line between them.
class RowsCard extends StatelessWidget {
  const RowsCard({super.key, required this.rows, this.indent = 50});
  final List<Widget> rows;

  /// Where the lines start: under the titles, past the icons.
  final double indent;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    return Material(
      color: c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.hairline),
      ),
      child: Column(
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) Divider(indent: indent),
            row,
          ],
        ],
      ),
    );
  }
}

/// "Region      Banaadir >": what it is, how it is set now, and a tap to open it.
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.value,
    this.accent = false,
    this.danger = false,
    this.opensPage = true,
  });
  final IconData icon;
  final String title;
  final String? value;
  final bool accent;
  final bool danger;

  /// False for a row that does something at once or leaves the app: no arrow.
  final bool opensPage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: danger
                        ? c.danger
                        : accent
                        ? c.accent
                        : c.muted,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    // With large text or a long value, the value goes under the title.
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      children: [
                        Text(
                          title,
                          style: t.bodyLarge!.copyWith(
                            fontWeight: accent ? FontWeight.w600 : null,
                            color: danger ? c.danger : null,
                          ),
                        ),
                        if (value case final v?)
                          Text(
                            v,
                            style: t.bodyMedium!.copyWith(
                              color: accent ? c.accent : c.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (opensPage)
                    Icon(Icons.chevron_right, size: 20, color: c.muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
