// Habit row: icon tile · name + streak · trailing check button or counter.
//
//   HabitRow(icon: AppIcons.book, palette: HabitPalette.lavender, name: 'Read 20 pages',
//            streakText: '12-day streak', trailing: CheckButton(...))

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_icon.dart';
import 'icon_tile.dart';

class HabitRow extends StatelessWidget {
  const HabitRow({
    super.key,
    required this.icon,
    required this.palette,
    required this.name,
    required this.streakText,
    required this.trailing,
    this.onTap,
    this.progress,
  });

  final String icon;
  final HabitPalette palette;
  final String name;
  final String streakText;
  final Widget trailing;
  final VoidCallback? onTap;

  /// 0..1 for habits that are counted, null for the others.
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          IconTile(icon: icon, palette: palette),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const AppIcon(AppIcons.flame, size: 13, color: AppColors.streak, strokeWidth: 2),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          streakText,
                          style: AppText.tabular(AppText.captionStrong),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (progress case final progress?) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: progress.clamp(0, 1)),
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        builder: (_, value, _) => LinearProgressIndicator(
                          value: value,
                          minHeight: 5,
                          color: palette.fg,
                          backgroundColor: palette.bg,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    );
  }
}
