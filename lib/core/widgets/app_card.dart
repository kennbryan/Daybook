// White card with a 1px line border, radius 24, no shadow.
//
//   AppCard(title: "Today's habits", actionText: 'All habits', onAction: () {}, child: ...)

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.title,
    this.titleStyle,
    this.trailing,
    this.actionText,
    this.onAction,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 14),
    this.radius = AppRadius.card,
    this.gap = 0,
    this.titleGap = 4,
    this.borderColor = AppColors.line,
    this.borderWidth = 1,
  });

  final Widget child;
  final String? title;
  final TextStyle? titleStyle;

  /// Right side of the title row (used when there is no action link).
  final Widget? trailing;
  final String? actionText;
  final VoidCallback? onAction;
  final EdgeInsets padding;
  final double radius;

  /// Gap between the title row and [child].
  final double gap;

  /// Bottom padding of the title row.
  final double titleGap;
  final Color borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    Widget? header;
    if (title != null) {
      final right = actionText != null
          ? Semantics(
              button: true,
              child: GestureDetector(
                onTap: onAction,
                behavior: HitTestBehavior.opaque,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 24),
                  child: Text(
                    actionText!,
                    style: AppText.custom(13, FontWeight.w700).copyWith(
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.ink,
                    ),
                  ),
                ),
              ),
            )
          : trailing;
      header = Padding(
        padding: EdgeInsets.only(bottom: titleGap),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title!, style: titleStyle ?? AppText.heading),
              ),
            ),
            ?right,
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ?header,
          if (header != null && gap > 0) SizedBox(height: gap),
          child,
        ],
      ),
    );
  }
}
