import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'format.dart';

/// Limits width on tablets so the phone layout scales cleanly.
class PhoneWidth extends StatelessWidget {
  const PhoneWidth({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: child,
    ),
  );
}

/// A full-height page built with [Column] and [Spacer] that scrolls when it does not
/// fit: a small phone, or large text chosen in the phone's settings.
class FillOrScroll extends StatelessWidget {
  const FillOrScroll({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: IntrinsicHeight(child: child),
      ),
    ),
  );
}

/// The app icon: folded pages rising into an arrow, on brand teal.
/// The same in light and dark, like the icon on the phone.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 64});
  final double size;

  /// Same teal as `ic_launcher_background` on Android.
  static const background = Color(0xFF0B5F59);

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(size * 0.24),
    ),
    child: SvgPicture.asset('assets/logo/mark.svg'),
  );
}

/// Small uppercase section label, like "SUBJECTS".
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.labelSmall),
        ),
        if (trailing case final w?)
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              heightFactor: 1,
              child: w,
            ),
          ),
      ],
    ),
  );
}

/// A quiet empty state: line icon, title and one line of help.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });
  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 40, 4, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: context.ds.muted, size: 28),
          const SizedBox(height: 16),
          Text(
            title,
            style: t.titleLarge!.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(body, style: t.bodyMedium!.copyWith(color: context.ds.muted)),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

/// Text the admin wrote, which can be Arabic: a question, an answer, an explanation.
class ContentText extends StatelessWidget {
  const ContentText(this.text, {super.key, this.style, this.direction});
  final String text;
  final TextStyle? style;

  /// Left out, the letters of the text decide.
  final TextDirection? direction;

  @override
  Widget build(BuildContext context) {
    final detected = directionOf(text);
    return Text(
      text,
      textDirection: direction ?? detected,
      // Arabic letters join: space between them pulls the words apart.
      style: detected == null
          ? style
          : (style ?? const TextStyle()).copyWith(letterSpacing: 0),
    );
  }
}
