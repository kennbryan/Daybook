// Tinted notice with an optional leading white icon tile.
//
//   NoticeCard(colors: StatusColors.noticeGood, icon: AppIcons.walk,
//              iconColor: HabitPalette.mint.fg, text: 'Rough day? ...')

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_icon.dart';

class NoticeCard extends StatelessWidget {
  const NoticeCard({
    super.key,
    required this.colors,
    required this.text,
    this.icon,
    this.iconColor,
    this.leading,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.radius = AppRadius.notice,
    this.textWeight = FontWeight.w500,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  final StatusColors colors;
  final String text;
  final String? icon;
  final Color? iconColor;

  /// Custom leading widget (overrides [icon]).
  final Widget? leading;
  final EdgeInsets padding;
  final double radius;
  final FontWeight textWeight;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    Widget? lead = leading;
    if (lead == null && icon != null) {
      lead = Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: AppIcon(icon!, size: 18, color: iconColor ?? colors.fg),
      );
    }
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: colors.bg,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: colors.border ?? colors.bg),
        ),
        child: Row(
          crossAxisAlignment: crossAxisAlignment,
          children: [
            if (lead != null) ...[lead, const SizedBox(width: 12)],
            Expanded(
              child: Text(
                text,
                style: AppText.custom(13, textWeight, color: colors.fg, height: 1.45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
