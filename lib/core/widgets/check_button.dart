// 44×44 check-off button. Lime when done, outlined grey when not.
//
//   CheckButton(done: true, habitName: 'Read 20 pages', onTap: () {})

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_icon.dart';

class CheckButton extends StatelessWidget {
  const CheckButton({
    super.key,
    required this.done,
    required this.habitName,
    required this.onTap,
  });

  final bool done;
  final String habitName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: done,
      label: done ? 'Undo $habitName' : 'Mark done: $habitName',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: done ? AppColors.accent : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: Border.all(
              color: done ? AppColors.accent : AppColors.checkOff,
              width: 1.5,
            ),
          ),
          child: AppIcon(
            AppIcons.check,
            size: 20,
            strokeWidth: 2.6,
            color: done ? AppColors.accentInk : AppColors.checkOff,
          ),
        ),
      ),
    );
  }
}
