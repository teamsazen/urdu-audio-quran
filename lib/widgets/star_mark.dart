import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The eight-pointed star (two overlapping squares) used for the logo and the
/// surah-number badges. [progress] draws the outline in, for the splash.
class StarMark extends StatelessWidget {
  const StarMark({
    super.key,
    required this.size,
    required this.color,
    this.fill,
    this.strokeWidth = 1.4,
    this.progress = 1,
    this.child,
  });

  final double size;
  final Color color;
  final Color? fill;
  final double strokeWidth;
  final double progress;
  final Widget? child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: StarPainter(color: color, fill: fill, strokeWidth: strokeWidth, progress: progress),
          child: child == null ? null : Center(child: child),
        ),
      );
}

class StarPainter extends CustomPainter {
  const StarPainter({required this.color, this.fill, this.strokeWidth = 1.4, this.progress = 1, this.inner = false});

  final Color color;
  final Color? fill;
  final double strokeWidth;
  final double progress;

  /// Also draw a small concentric star, as in the logo.
  final bool inner;

  static Path starPath(Offset c, double r) {
    final path = Path();
    for (var i = 0; i < 16; i++) {
      // Alternate outer points and inner corners of the two squares.
      final radius = i.isEven ? r : r * 0.7654; // cos(22.5°) / cos(45°)·… ≈ inner corner radius
      final a = -math.pi / 2 + i * math.pi / 8;
      final p = c + Offset(math.cos(a), math.sin(a)) * radius;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - strokeWidth;
    final star = starPath(c, r);
    if (fill != null) canvas.drawPath(star, Paint()..color = fill!);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    _drawPartial(canvas, star, stroke);
    if (inner) _drawPartial(canvas, starPath(c, r * 0.56), stroke..strokeWidth = strokeWidth * 0.7);
  }

  void _drawPartial(Canvas canvas, Path path, Paint paint) {
    if (progress >= 1) {
      canvas.drawPath(path, paint);
      return;
    }
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * progress.clamp(0, 1)), paint);
    }
  }

  @override
  bool shouldRepaint(StarPainter old) =>
      old.color != color || old.fill != fill || old.progress != progress || old.strokeWidth != strokeWidth || old.inner != inner;
}
