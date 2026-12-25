import 'package:flutter/widgets.dart';

import '../theme/gridwell_theme.dart';
import 'board_geometry.dart';

/// Lime rings round the squares the coach asks for, breathing gently so the
/// eye finds them. Painted over the board; takes no touches.
class CoachRings extends StatefulWidget {
  const CoachRings({super.key, required this.geometry, required this.cells});

  final BoardGeometry geometry;

  /// Row-major cell indices.
  final List<int> cells;

  @override
  State<CoachRings> createState() => _CoachRingsState();
}

class _CoachRingsState extends State<CoachRings> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            size: widget.geometry.totalSize,
            painter: _RingPainter(widget.geometry, widget.cells, context.palette.lime, context.palette.accent, _c),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.geometry, this.cells, this.lime, this.accent, this.t) : super(repaint: t);

  final BoardGeometry geometry;
  final List<int> cells;
  final Color lime;
  final Color accent;
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final v = Curves.easeInOut.transform(t.value);
    final fill = Paint()..color = lime.withValues(alpha: 0.18 + 0.3 * v);
    // Lime alone is faint on the light board; the accent keeps the edge clear.
    final ring = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 + v;
    for (final i in cells) {
      final r = geometry.cellSquare(i ~/ geometry.columns, i % geometry.columns).deflate(2);
      canvas.drawRect(r, fill);
      canvas.drawRect(r, ring);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.cells != cells || old.geometry.cell != geometry.cell || old.lime != lime || old.accent != accent;
}
