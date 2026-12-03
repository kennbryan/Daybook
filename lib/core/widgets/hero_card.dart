// Dark "hero" card: ink background, radius 26.
//
//   HeroCard(padding: EdgeInsets.all(18), child: ...)

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(AppRadius.hero),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: AppColors.textOnInk),
        child: child,
      ),
    );
  }
}
