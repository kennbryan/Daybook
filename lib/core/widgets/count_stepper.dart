// "5/8" counter with a + button that turns into a lime check when full.
//
//   CountStepper(value: 5, target: 8, unitLabel: 'glass of water', onIncrement: () {})

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_icon.dart';

class CountStepper extends StatelessWidget {
  const CountStepper({
    super.key,
    required this.value,
    required this.target,
    required this.onIncrement,
    this.unitLabel = 'one',
  });

  final int value;
  final int target;
  final VoidCallback? onIncrement;

  /// Used in the semantics label: "Add one {unitLabel}".
  final String unitLabel;

  @override
  Widget build(BuildContext context) {
    final full = value >= target;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$value/$target',
          style: AppText.tabular(AppText.custom(13, FontWeight.w700)),
        ),
        const SizedBox(width: 8),
        Semantics(
          button: true,
          label: full ? 'Reset $unitLabel count' : 'Add one $unitLabel',
          excludeSemantics: true,
          onTap: onIncrement,
          child: GestureDetector(
            onTap: onIncrement,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: full ? AppColors.accent : AppColors.bg,
                borderRadius: BorderRadius.circular(AppRadius.button),
              ),
              child: AppIcon(
                full ? AppIcons.check : AppIcons.plus,
                size: 20,
                strokeWidth: full ? 2.6 : 2.4,
                color: full ? AppColors.accentInk : AppColors.ink,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
