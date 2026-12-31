// Full-width lime button, height 54.
//
//   PrimaryButton(label: 'Save check-in', showCheck: true, onPressed: () {})

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_icon.dart';

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.showCheck = false,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool showCheck;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onPressed : null,
      child: GestureDetector(
        onTap: enabled ? onPressed : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled || loading ? 1 : 0.5,
          child: Container(
            height: 54,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(AppRadius.primaryButton),
            ),
            child: loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.accentInk),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (showCheck) ...[
                        const AppIcon(AppIcons.check, size: 20, strokeWidth: 2.4, color: AppColors.accentInk),
                        const SizedBox(width: 8),
                      ],
                      Text(label, style: AppText.custom(16, FontWeight.w700, color: AppColors.accentInk)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
