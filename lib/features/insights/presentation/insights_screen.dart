import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/hero_card.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../data/insight.dart';
import '../providers/insights_providers.dart';

class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(insightsProvider);
    final insight = s.insight;

    Future<void> regenerate() async {
      final error = await ref.read(insightsProvider.notifier).regenerate();
      if (error != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      }
    }

    final cards = insight.cards.take(2).toList();

    return ScreenScroll(
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text('Insights', style: AppText.title)),
                  const SizedBox(height: 2),
                  Text('Week ${insight.weekNumber} · last 30 days',
                      style: AppText.custom(13, FontWeight.w500, color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            HeaderButton(
              semanticLabel: 'Regenerate insight',
              onTap: regenerate,
              child: const AppIcon(AppIcons.refresh, size: 19, color: AppColors.ink),
            ),
          ],
        ),
        _Headline(insight: insight, loading: s.loading),
        if (insight.moodByHabit.isNotEmpty) _MoodChart(rows: insight.moodByHabit),
        if (cards.isNotEmpty)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: _InsightCardView(card: cards[i])),
                ],
                if (cards.length == 1) const Expanded(child: SizedBox()),
              ],
            ),
          ),
        if (insight.tip.isNotEmpty) _Tip(text: insight.tip),
      ],
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline({required this.insight, required this.loading});

  final WeeklyInsight insight;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Weekly headline',
      container: true,
      liveRegion: true,
      child: HeroCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppIcon(AppIcons.sparkle, size: 13, strokeWidth: 2.2, color: AppColors.accentInk),
                  const SizedBox(width: 6),
                  Text('Weekly insight',
                      style: AppText.custom(12, FontWeight.w700, color: AppColors.accentInk)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: loading
                  ? Row(
                      key: const ValueKey('loading'),
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.accent),
                        ),
                        const SizedBox(width: 12),
                        Text('Reading your last 30 days…',
                            style: AppText.custom(17, FontWeight.w600, color: AppColors.mutedOnInk)),
                      ],
                    )
                  : Text(
                      insight.headline,
                      key: ValueKey(insight.headline),
                      style: AppText.headline.copyWith(color: AppColors.textOnInk, letterSpacing: -0.46),
                    ),
            ),
            const SizedBox(height: 10),
            Text(
              '${insight.checkInDays} ${insight.checkInDays == 1 ? 'check-in' : 'check-ins'} · ${insight.updatedLabel}',
              style: AppText.custom(12, FontWeight.w500, color: AppColors.mutedOnInk),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoodChart extends StatelessWidget {
  const _MoodChart({required this.rows});

  final List<MoodByHabit> rows;

  @override
  Widget build(BuildContext context) {
    Widget legend(Color c, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: 4),
            Text(label, style: AppText.tiny),
          ],
        );

    return Semantics(
      label: 'Average mood on days you did or skipped each habit',
      container: true,
      child: AppCard(
        title: 'Mood on days you…',
        titleStyle: AppText.headingSm,
        titleGap: 0,
        gap: 12,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        trailing: ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              legend(AppColors.ink, 'did it'),
              const SizedBox(width: 10),
              legend(AppColors.checkOff, 'skipped'),
            ],
          ),
        ),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _MoodRow(row: rows[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _MoodRow extends StatelessWidget {
  const _MoodRow({required this.row});

  final MoodByHabit row;

  @override
  Widget build(BuildContext context) {
    final diff = row.diff;
    final diffText = '${diff >= 0 ? '+' : '−'}${diff.abs().toStringAsFixed(1)}';

    Widget bar(double value, Color fill, Color textColor) => Row(
          children: [
            Expanded(
              child: Container(
                height: 9,
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: (value / 5).clamp(0, 1),
                  heightFactor: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 22,
              child: Text(
                value.toStringAsFixed(1),
                textAlign: TextAlign.right,
                style: AppText.tabular(AppText.custom(11, FontWeight.w700, color: textColor)),
              ),
            ),
          ],
        );

    return Semantics(
      label: '${row.label}: mood ${row.done.toStringAsFixed(1)} when done, '
          '${row.missed.toStringAsFixed(1)} when skipped',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(row.label, style: AppText.custom(13, FontWeight.w600))),
              Text(
                diffText,
                style: AppText.custom(13, FontWeight.w800,
                    color: diff >= 0.5 ? AppColors.incomeText : AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 5),
          bar(row.done, AppColors.ink, AppColors.ink),
          const SizedBox(height: 5),
          bar(row.missed, AppColors.checkOff, AppColors.muted),
        ],
      ),
    );
  }
}

class _InsightCardView extends StatelessWidget {
  const _InsightCardView({required this.card});

  final InsightCard card;

  Color get _metricColor => switch (card.type) {
        'sleep' || 'energy' || 'keystone' => AppColors.metricSleep,
        'struggle' => AppColors.metricSpend,
        'mood' || 'trend' || 'streak' => AppColors.incomeText,
        _ => AppColors.ink,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(card.metric,
              style: AppText.tabular(AppText.custom(26, FontWeight.w800, color: _metricColor, ls: -0.78))),
          const SizedBox(height: 5),
          Text(card.title, style: AppText.custom(14, FontWeight.w700)),
          const SizedBox(height: 5),
          Text(card.body, style: AppText.custom(12, FontWeight.w500, color: AppColors.muted, height: 1.45)),
        ],
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    const c = StatusColors.noticeTip;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(AppRadius.smallCard),
        border: Border.all(color: c.border!),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(8)),
            child: Text('Tip', style: AppText.custom(12, FontWeight.w800, color: AppColors.accentInk)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: AppText.custom(13, FontWeight.w600, color: c.fg, height: 1.45)),
          ),
        ],
      ),
    );
  }
}
