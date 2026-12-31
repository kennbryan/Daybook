// Five mood faces with labels. Radio semantics.
//
//   MoodPicker(value: 2, onChanged: (m) {})

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'mood_face.dart';
import 'outline_ring.dart';

class MoodPicker extends StatelessWidget {
  const MoodPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.faceSize = 52,
  });

  /// 1..5, or null when nothing is picked yet.
  final int? value;
  final ValueChanged<int> onChanged;
  final double faceSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Mood',
      container: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(2, 6, 2, 0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var m = 1; m <= 5; m++) _MoodOption(
              mood: m,
              selected: value == m,
              faceSize: faceSize,
              onTap: () => onChanged(m),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoodOption extends StatelessWidget {
  const _MoodOption({
    required this.mood,
    required this.selected,
    required this.faceSize,
    required this.onTap,
  });

  final int mood;
  final bool selected;
  final double faceSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = AppColors.moodLabels[mood - 1];
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 56),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: selected ? 1.12 : 1,
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOut,
                child: AnimatedOpacity(
                  opacity: selected ? 1 : 0.5,
                  duration: const Duration(milliseconds: 150),
                  child: OutlineRing(
                    enabled: selected,
                    circle: true,
                    gap: 3,
                    gapColor: AppColors.surface,
                    width: 2,
                    color: AppColors.ink,
                    child: MoodFace(mood: mood, size: faceSize),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: AppText.custom(
                  12,
                  selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.ink : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
