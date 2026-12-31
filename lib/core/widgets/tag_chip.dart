// Pill-shaped toggle chip.
//
//   TagChip(label: 'Study', selected: true, onTap: () {})

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class TagChip extends StatelessWidget {
  const TagChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? AppColors.ink : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: selected ? AppColors.ink : AppColors.line),
          ),
          // widthFactor 1 keeps the chip as wide as its label (no stretching in a Wrap).
          child: Align(
            widthFactor: 1,
            child: Text(
              label,
              style: AppText.custom(13, FontWeight.w600,
                  color: selected ? AppColors.surface : AppColors.ink),
            ),
          ),
        ),
      ),
    );
  }
}
