// Five equal number buttons (energy 1–5).
//
//   SegmentedNumbers(value: 2, onChanged: (v) {}, semanticLabel: 'Energy')

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class SegmentedNumbers extends StatelessWidget {
  const SegmentedNumbers({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 5,
    this.semanticLabel,
  });

  final int? value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      container: true,
      child: Row(
        children: [
          for (var v = min; v <= max; v++) ...[
            if (v > min) const SizedBox(width: 6),
            Expanded(
              child: Semantics(
                inMutuallyExclusiveGroup: true,
                checked: value == v,
                button: true,
                label: '${semanticLabel ?? ''} $v'.trim(),
                excludeSemantics: true,
                onTap: () => onChanged(v),
                child: GestureDetector(
                  onTap: () => onChanged(v),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: value == v ? AppColors.ink : AppColors.bg,
                      borderRadius: BorderRadius.circular(AppRadius.button),
                    ),
                    child: Text(
                      '$v',
                      style: AppText.custom(15, FontWeight.w700,
                          color: value == v ? AppColors.surface : AppColors.ink),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
