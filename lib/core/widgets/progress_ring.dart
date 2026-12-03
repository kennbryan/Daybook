// 76×76 completion ring for the dark hero card. Animates value changes.
//
//   ProgressRing(value: 0.4, semanticLabel: '2 of 5 habits done')

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.semanticLabel,
    this.size = 76,
    this.stroke = 9,
  });

  /// 0..1
  final double value;
  final String? semanticLabel;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final pct = '${(value * 100).round()}%';
    return Semantics(
      label: semanticLabel ?? pct,
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0, 1)),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(v, stroke),
            child: Center(
              child: Text(
                pct,
                style: AppText.tabular(
                  AppText.custom(17, FontWeight.w800, color: AppColors.textOnInk),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.stroke);

  final double value;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    // Matches the SVG: r = 30 inside a 76 box with a 9 stroke.
    final radius = (size.width - stroke) / 2 - 3.5 * size.width / 76;
    final center = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.inkTrack
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (value <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * value,
      false,
      Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}
