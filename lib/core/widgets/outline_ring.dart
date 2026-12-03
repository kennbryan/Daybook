// Draws a focus-style ring outside a child without changing its layout size
// (the Flutter equivalent of CSS `box-shadow: 0 0 0 gap gapColor, 0 0 0 gap+width ring`).
//
//   OutlineRing(gap: 2, gapColor: Colors.white, width: 1.5, color: AppColors.ink,
//               radius: 5, child: cell)

import 'package:flutter/material.dart';

class OutlineRing extends StatelessWidget {
  const OutlineRing({
    super.key,
    required this.child,
    required this.color,
    this.width = 2,
    this.gap = 0,
    this.gapColor = Colors.transparent,
    this.circle = false,
    this.radius = 0,
    this.enabled = true,
  });

  final Widget child;
  final Color color;
  final double width;
  final double gap;
  final Color gapColor;
  final bool circle;

  /// Corner radius of the child (ignored when [circle]).
  final double radius;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final out = gap + width;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -out,
          top: -out,
          right: -out,
          bottom: -out,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: gapColor,
              shape: circle ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: circle ? null : BorderRadius.circular(radius + out),
              border: Border.all(color: color, width: width),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
