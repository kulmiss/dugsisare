import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Coloured paper that falls once over the page. Taps go through it.
class Confetti extends StatefulWidget {
  const Confetti({super.key, required this.colors});
  final List<Color> colors;

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti>
    with SingleTickerProviderStateMixin {
  late final _fall = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..forward();
  late final _pieces = [
    for (final random = Random(7); _made < 90; _made++)
      _Piece(random, widget.colors[_made % widget.colors.length]),
  ];
  var _made = 0;

  @override
  void dispose() {
    _fall.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(_pieces, _fall),
        ),
      ),
    ),
  );
}

class _Piece {
  _Piece(Random r, this.color)
    : x = r.nextDouble(),
      delay = r.nextDouble() * 0.3,
      sway = 0.02 + r.nextDouble() * 0.05,
      turns = 2 + r.nextDouble() * 4,
      start = r.nextDouble() * 2 * pi,
      size = 6 + r.nextDouble() * 5,
      round = r.nextInt(3) == 0;
  final Color color;
  final double x, delay, sway, turns, start, size;
  final bool round;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.fall) : super(repaint: fall);
  final List<_Piece> pieces;
  final Animation<double> fall;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in pieces) {
      final t = (fall.value - p.delay) / 0.7;
      if (t <= 0 || t >= 1) continue;
      final angle = p.start + t * p.turns * pi;
      canvas
        ..save()
        ..translate(
          (p.x + sin(angle) * p.sway) * size.width,
          (Curves.easeIn.transform(t) * 1.1 - 0.05) * size.height,
        )
        ..rotate(angle);
      paint.color = p.color.withValues(alpha: t > 0.8 ? (1 - t) * 5 : 1);
      final box = Rect.fromCenter(
        center: Offset.zero,
        width: p.size,
        // Seen from the side while it turns.
        height: p.round ? p.size : p.size * (0.3 + 0.7 * cos(angle).abs()),
      );
      p.round ? canvas.drawOval(box, paint) : canvas.drawRect(box, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.pieces != pieces;
}
