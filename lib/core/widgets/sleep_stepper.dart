// "Sleep last night" stepper, 0–14 h in 0.5 steps.
//
//   SleepStepper(hours: 5.5, onChanged: (h) {})

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_icon.dart';

class SleepStepper extends StatelessWidget {
  const SleepStepper({
    super.key,
    required this.hours,
    required this.onChanged,
    this.min = 0,
    this.max = 14,
    this.step = 0.5,
  });

  final double hours;
  final ValueChanged<double> onChanged;
  final double min;
  final double max;
  final double step;

  static String format(double h) {
    final s = h.toStringAsFixed(1);
    return '${s.endsWith('.0') ? s.substring(0, s.length - 2) : s} h';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const AppIcon(AppIcons.moon, size: 20, color: AppColors.ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Sleep last night', style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          _StepButton(
            icon: AppIcons.minus,
            label: 'Less sleep',
            onTap: hours > min ? () => onChanged((hours - step).clamp(min, max)) : null,
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 52),
            child: Semantics(
              liveRegion: true,
              child: Text(
                format(hours),
                textAlign: TextAlign.center,
                style: AppText.tabular(AppText.custom(17, FontWeight.w700)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _StepButton(
            icon: AppIcons.plus,
            label: 'More sleep',
            onTap: hours < max ? () => onChanged((hours + step).clamp(min, max)) : null,
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.label, required this.onTap});

  final String icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: AppColors.line),
          ),
          child: AppIcon(icon, size: 18, strokeWidth: 2.2,
              color: onTap == null ? AppColors.checkOff : AppColors.ink),
        ),
      ),
    );
  }
}
