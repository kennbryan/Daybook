// A box with a 1px dashed rounded border (future heatmap days, photo placeholders).
//
//   DashedBorderBox(width: 18, height: 18, radius: 5, color: AppColors.line)

import 'package:flutter/material.dart';

class DashedBorderBox extends StatelessWidget {
  const DashedBorderBox({
    super.key,
    this.width,
    this.height,
    required this.radius,
    required this.color,
    this.fill = Colors.transparent,
    this.strokeWidth = 1,
    this.dash = 3,
    this.gap = 2,
    this.child,
  });

  final double? width;
  final double? height;
  final double radius;
  final Color color;
  final Color fill;
  final double strokeWidth;
  final double dash;
  final double gap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRRectPainter(
        radius: radius,
        color: color,
        fill: fill,
        strokeWidth: strokeWidth,
        dash: dash,
        gap: gap,
      ),
      child: SizedBox(width: width, height: height, child: child),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  _DashedRRectPainter({
    required this.radius,
    required this.color,
    required this.fill,
    required this.strokeWidth,
    required this.dash,
    required this.gap,
  });

  final double radius;
  final Color color;
  final Color fill;
  final double strokeWidth;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = strokeWidth / 2;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, inset, size.width - strokeWidth, size.height - strokeWidth),
      Radius.circular(radius - inset),
    );
    if (fill.a > 0) canvas.drawRRect(rrect, Paint()..color = fill);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectPainter old) =>
      old.color != color || old.radius != radius || old.fill != fill;
}
