// 7 rows (Mon…Sun) × N week columns, column-major, with a Less/More legend.
//
//   Heatmap(cells: [HeatCell(level: 2), ..., HeatCell.today(2), HeatCell.future()])

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'dashed_border_box.dart';
import 'outline_ring.dart';

class HeatCell {
  const HeatCell({required this.level, this.isToday = false, this.isFuture = false});
  const HeatCell.today(this.level)
      : isToday = true,
        isFuture = false;
  const HeatCell.future()
      : level = 0,
        isToday = false,
        isFuture = true;

  /// 0..3, see [AppColors.heat].
  final int level;
  final bool isToday;
  final bool isFuture;

  /// Full weeks up to the current one: past days, today, then the days left.
  static List<HeatCell> weeks(List<int> pastLevels, int todayLevel) => [
        for (final l in pastLevels) HeatCell(level: l),
        HeatCell.today(todayLevel),
        for (var i = pastLevels.length + 1; i % 7 != 0; i++) const HeatCell.future(),
      ];

  /// Maps a completion ratio (0..1) to a shade level.
  static int levelFor(double ratio) {
    if (ratio <= 0) return 0;
    if (ratio < 0.5) return 1;
    if (ratio < 1) return 2;
    return 3;
  }
}

class Heatmap extends StatelessWidget {
  const Heatmap({
    super.key,
    required this.cells,
    this.cell = 18,
    this.gap = 4,
    this.semanticLabel = 'Heatmap of daily habit completion',
    this.showLegend = true,
  });

  /// Column-major: cells[week * 7 + weekday], weekday 0 = Monday.
  final List<HeatCell> cells;
  final double cell;
  final double gap;
  final String semanticLabel;
  final bool showLegend;

  @override
  Widget build(BuildContext context) {
    final weeks = (cells.length / 7).ceil();
    const labels = ['M', '', 'W', '', 'F', '', 'S'];

    final grid = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var r = 0; r < 7; r++) ...[
              if (r > 0) SizedBox(height: gap),
              SizedBox(
                height: cell,
                child: Center(child: Text(labels[r], style: AppText.tiny)),
              ),
            ],
          ],
        ),
        const SizedBox(width: 8),
        Semantics(
          label: semanticLabel,
          excludeSemantics: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var w = 0; w < weeks; w++) ...[
                if (w > 0) SizedBox(width: gap),
                Column(
                  children: [
                    for (var d = 0; d < 7; d++) ...[
                      if (d > 0) SizedBox(height: gap),
                      _cell(w * 7 + d < cells.length ? cells[w * 7 + d] : const HeatCell.future()),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: grid,
        ),
        if (showLegend) ...[
          const SizedBox(height: 12),
          const _Legend(),
        ],
      ],
    );
  }

  Widget _cell(HeatCell c) {
    if (c.isFuture) {
      return DashedBorderBox(width: cell, height: cell, radius: 5, color: AppColors.line);
    }
    final box = Container(
      width: cell,
      height: cell,
      decoration: BoxDecoration(
        color: AppColors.heat[c.level.clamp(0, 3)],
        borderRadius: BorderRadius.circular(5),
      ),
    );
    return OutlineRing(
      enabled: c.isToday,
      radius: 5,
      gap: 2,
      gapColor: AppColors.surface,
      width: 1.5,
      color: AppColors.ink,
      child: box,
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text('Less', style: AppText.tiny),
          const SizedBox(width: 8),
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: AppColors.heat[i],
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
          const SizedBox(width: 8),
          Text('More', style: AppText.tiny),
        ],
      ),
    );
  }
}
