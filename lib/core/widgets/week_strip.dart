// Seven days with completion circles, for the dark hero card.
//
//   WeekStrip(days: [WeekStripDay(label: 'T', day: 20, ratio: 1), ...])

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'outline_ring.dart';

class WeekStripDay {
  const WeekStripDay({
    required this.label,
    required this.day,
    required this.ratio,
    this.isToday = false,
  });

  final String label;
  final int day;

  /// Share of scheduled habits completed (0..1).
  final double ratio;
  final bool isToday;
}

class WeekStrip extends StatelessWidget {
  const WeekStrip({super.key, required this.days});

  final List<WeekStripDay> days;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < days.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(child: _Day(days[i])),
        ],
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day(this.d);

  final WeekStripDay d;

  @override
  Widget build(BuildContext context) {
    final perfect = d.ratio >= 1;
    Color fill;
    Color text;
    Border? border;
    if (d.isToday && !perfect) {
      fill = AppColors.ink;
      text = AppColors.textOnInk;
    } else if (perfect) {
      fill = AppColors.accent;
      text = AppColors.accentInk;
    } else if (d.ratio >= 0.5) {
      fill = Colors.transparent;
      text = AppColors.textOnInk;
      border = Border.all(color: AppColors.accent, width: 2);
    } else {
      fill = AppColors.inkTrack;
      text = AppColors.mutedOnInk;
    }

    final circle = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle, border: border),
      child: Text(
        '${d.day}',
        style: AppText.tabular(AppText.custom(11, FontWeight.w700, color: text)),
      ),
    );

    return Semantics(
      label: '${d.isToday ? 'Today, ' : ''}day ${d.day}: ${(d.ratio * 100).round()}% done',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            d.label,
            style: AppText.custom(11, FontWeight.w600,
                color: d.isToday ? AppColors.textOnInk : AppColors.mutedOnInk),
          ),
          const SizedBox(height: 6),
          OutlineRing(
            enabled: d.isToday,
            circle: true,
            color: AppColors.textOnInk,
            width: 2,
            gap: perfect ? 2 : 0,
            gapColor: AppColors.ink,
            child: circle,
          ),
        ],
      ),
    );
  }
}
