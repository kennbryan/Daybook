// Mood face drawn on a 44×44 coordinate box, scaled to [size].
//
//   MoodFace(mood: 2, size: 52)

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class MoodFace extends StatelessWidget {
  const MoodFace({super.key, required this.mood, this.size = 44});

  /// 1 (Awful) … 5 (Great)
  final int mood;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MoodFacePainter(mood.clamp(1, 5))),
    );
  }
}

class _MoodFacePainter extends CustomPainter {
  _MoodFacePainter(this.mood);

  final int mood;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 44;
    canvas.save();
    canvas.scale(s);

    canvas.drawCircle(const Offset(22, 22), 22, Paint()..color = AppColors.mood[mood - 1]);
    final ink = Paint()..color = AppColors.ink;
    canvas.drawCircle(const Offset(16, 19), 2.2, ink);
    canvas.drawCircle(const Offset(28, 19), 2.2, ink);

    final mouth = Path();
    switch (mood) {
      case 1:
        mouth
          ..moveTo(15, 31)
          ..quadraticBezierTo(22, 25, 29, 31);
      case 2:
        mouth
          ..moveTo(16, 30)
          ..quadraticBezierTo(22, 27, 28, 30);
      case 3:
        mouth
          ..moveTo(16, 29)
          ..lineTo(28, 29);
      case 4:
        mouth
          ..moveTo(16, 27)
          ..quadraticBezierTo(22, 30, 28, 27);
      default:
        mouth
          ..moveTo(15, 26)
          ..quadraticBezierTo(22, 33, 29, 26);
    }
    canvas.drawPath(
      mouth,
      Paint()
        ..color = AppColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MoodFacePainter old) => old.mood != mood;
}
