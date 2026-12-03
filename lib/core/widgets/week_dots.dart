// Last-7-days bars for a habit row.
//
//   WeekDots(days: [DotState.done, DotState.missed, ..., DotState.pending])

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum DotState { done, missed, pending }

class WeekDots extends StatelessWidget {
  const WeekDots({super.key, required this.days});

  final List<DotState> days;

  @override
  Widget build(BuildContext context) {
    final done = days.where((d) => d == DotState.done).length;
    return Semantics(
      label: 'Done $done of the last ${days.length} days',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < days.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 14,
              height: 6,
              decoration: BoxDecoration(
                color: switch (days[i]) {
                  DotState.done => AppColors.ink,
                  DotState.missed => AppColors.line,
                  DotState.pending => Colors.transparent,
                },
                borderRadius: BorderRadius.circular(3),
                border: days[i] == DotState.pending
                    ? Border.all(color: AppColors.ink, width: 1.5)
                    : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
