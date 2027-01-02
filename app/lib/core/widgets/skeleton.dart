import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../theme/app_theme.dart';
import 'ds_rows.dart';

/// Grey shapes where the content will be, shown only when nothing is saved on the phone
/// yet. They breathe slowly; phones with animations switched off show them still.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.child});
  final Widget child;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final _opacity = Tween(
    begin: 1.0,
    end: 0.45,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).loading,
    child: FadeTransition(
      opacity: _opacity,
      child: RepaintBoundary(child: widget.child),
    ),
  );
}

/// One grey line or box. [widthFactor] is a part of the room there is.
class SkeletonBar extends StatelessWidget {
  const SkeletonBar({
    super.key,
    this.widthFactor = 1,
    this.height = 12,
    this.radius = 6,
  });
  final double widthFactor;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    alignment: AlignmentDirectional.centerStart,
    widthFactor: widthFactor,
    child: Container(
      height: height,
      decoration: BoxDecoration(
        color: context.ds.hairline,
        borderRadius: BorderRadius.circular(radius),
      ),
    ),
  );
}

/// A list of exams, books, messages or payments.
class SkeletonRows extends StatelessWidget {
  const SkeletonRows({super.key, this.count = 5, this.lead = true});
  final int count;

  /// The box with the year on the left.
  final bool lead;

  @override
  Widget build(BuildContext context) => Skeleton(
    child: Column(
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                if (lead) ...[
                  const SizedBox(
                    width: 44,
                    child: SkeletonBar(height: 48, radius: 8),
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBar(widthFactor: i.isEven ? 0.7 : 0.55),
                      const SizedBox(height: 10),
                      const SkeletonBar(widthFactor: 0.3, height: 10),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// The subjects on Home: two columns in a card.
class SkeletonGrid extends StatelessWidget {
  const SkeletonGrid({super.key, this.rows = 3});
  final int rows;

  static const _cell = Padding(
    padding: EdgeInsets.fromLTRB(14, 14, 14, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 18, child: SkeletonBar(height: 18)),
        SizedBox(height: 20),
        SkeletonBar(widthFactor: 0.7),
        SizedBox(height: 10),
        SkeletonBar(widthFactor: 0.4, height: 10),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Skeleton(
    child: Hairline(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < rows; i++) ...[
            if (i > 0) const Divider(),
            const Row(
              children: [
                Expanded(child: _cell),
                Expanded(child: _cell),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

/// A heading with cards below it: an exam, a quiz, progress, badges, the study plan.
class SkeletonCards extends StatelessWidget {
  const SkeletonCards({super.key, this.count = 3, this.height = 84});
  final int count;
  final double height;

  @override
  Widget build(BuildContext context) => Skeleton(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SkeletonBar(widthFactor: 0.6, height: 18),
        const SizedBox(height: 12),
        const SkeletonBar(widthFactor: 0.35),
        const SizedBox(height: 24),
        for (var i = 0; i < count; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SkeletonBar(height: height, radius: 14),
          ),
      ],
    ),
  );
}
