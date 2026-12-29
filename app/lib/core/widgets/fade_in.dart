import 'package:material_ui/material_ui.dart';

/// Fades [child] in, with a small move, each time [trigger] changes: another tab,
/// the next question, a page that finished loading. The first build shows at once.
///
/// Only the new content is drawn, so this stays smooth on slow phones. Phones with
/// animations switched off skip it.
class FadeIn extends StatefulWidget {
  const FadeIn({
    super.key,
    required this.trigger,
    required this.child,
    this.from = const Offset(0, 0.012),
  });

  final Object? trigger;
  final Widget child;

  /// Where the content starts, as a part of its own size.
  final Offset from;

  @override
  State<FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<FadeIn> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );
  late final _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );

  @override
  void didUpdateWidget(FadeIn old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _curve,
    child: SlideTransition(
      position: Tween(begin: widget.from, end: Offset.zero).animate(_curve),
      // Moved as one picture instead of being painted again for every frame.
      child: RepaintBoundary(child: widget.child),
    ),
  );
}
