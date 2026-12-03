// 40×40 habit icon tile.
//
//   IconTile(icon: AppIcons.book, palette: HabitPalette.lavender)

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_icon.dart';

class IconTile extends StatelessWidget {
  const IconTile({
    super.key,
    required this.icon,
    required this.palette,
    this.size = 40,
    this.iconSize = 20,
    this.radius = AppRadius.tile,
  });

  final String icon;
  final HabitPalette palette;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: AppIcon(icon, size: iconSize, color: palette.fg),
    );
  }
}
