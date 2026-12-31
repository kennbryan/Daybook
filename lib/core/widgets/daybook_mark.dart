// The Daybook logo: a sun rising out of an open book. Same drawing as the
// launcher icon (res/drawable/ic_launcher_foreground.xml).
//
//   DaybookMark(size: 48)

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class DaybookMark extends StatelessWidget {
  const DaybookMark({super.key, required this.size, this.sun = 1, this.rays = 1});

  final double size;

  /// 0 = the sun is still behind the book, 1 = risen. The splash animates it.
  final double sun;

  /// 0 = no rays yet, 1 = all of them.
  final double rays;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _MarkPainter(sun, rays));
}

/// Drawn in a 100×100 box.
class _MarkPainter extends CustomPainter {
  _MarkPainter(this.sun, this.rays);

  final double sun;
  final double rays;

  static final _pages = Path()
    ..moveTo(47, 90)
    ..cubicTo(38, 82, 26, 79, 12, 79)
    ..arcToPoint(const Offset(8, 75), radius: const Radius.circular(4))
    ..lineTo(8, 58)
    ..arcToPoint(const Offset(12, 54), radius: const Radius.circular(4))
    ..cubicTo(27, 54, 39, 57, 47, 64)
    ..close()
    ..moveTo(53, 90)
    ..cubicTo(62, 82, 74, 79, 88, 79)
    ..arcToPoint(const Offset(92, 75), radius: const Radius.circular(4), clockwise: false)
    ..lineTo(92, 58)
    ..arcToPoint(const Offset(88, 54), radius: const Radius.circular(4), clockwise: false)
    ..cubicTo(73, 54, 61, 57, 53, 64)
    ..close();

  /// Everything above the pages. The sun only shows here.
  static final _sky = Path()
    ..moveTo(-20, -20)
    ..lineTo(120, -20)
    ..lineTo(120, 49)
    ..lineTo(88, 49)
    ..cubicTo(73, 49, 59, 52, 50, 60)
    ..cubicTo(41, 52, 27, 49, 12, 49)
    ..lineTo(-20, 49)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100);
    canvas.drawPath(_pages, Paint()..color = AppColors.textOnInk);
    canvas.clipPath(_sky);
    canvas.drawCircle(Offset(50, 49 + 32 * (1 - sun)), 19, Paint()..color = AppColors.accent);

    final ray = Paint()
      ..color = AppColors.accent
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 5; i++) {
      // From left to right, each a little after the one before.
      final grown = (rays * 1.8 - i * 0.2).clamp(0.0, 1.0);
      if (grown == 0) continue;
      final angle = math.pi * (0.9 - 0.2 * i);
      final direction = Offset(math.cos(angle), -math.sin(angle));
      const center = Offset(50, 49);
      canvas.drawLine(center + direction * 28, center + direction * (28 + 8 * grown), ray);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.sun != sun || old.rays != rays;
}
