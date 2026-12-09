import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/heatmap.dart';
import '../../../core/widgets/hero_card.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../../core/widgets/notice_card.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../../../core/utils/format.dart';
import '../../insights/providers/insights_providers.dart';
import '../data/habit.dart';
import '../providers/habits_providers.dart';
import 'habit_visuals.dart';

class HabitDetailScreen extends ConsumerWidget {
  const HabitDetailScreen({super.key, required this.habitId});

  final String habitId;

  /// Per-habit 12-week grid: real recent history, deterministic filler before it.
  static List<HeatCell> _cells(Habit h, bool doneToday, DateTime now) {
    var seed = h.id.codeUnits.fold<int>(11, (a, c) => (a * 31 + c) % 233280);
    double rand() {
      seed = (seed * 9301 + 49297) % 233280;
      return seed / 233280;
    }

    final todayIndex = 77 + now.weekday - 1;
    final cells = <HeatCell>[];
    for (var i = 0; i < 84; i++) {
      final daysAgo = todayIndex - i;
      if (daysAgo < 0) {
        cells.add(const HeatCell.future());
      } else if (daysAgo == 0) {
        cells.add(HeatCell.today(doneToday ? 3 : 0));
      } else if (daysAgo <= h.history.length) {
        cells.add(HeatCell(level: h.history[h.history.length - daysAgo] == true ? 3 : 0));
      } else {
        cells.add(HeatCell(level: rand() < h.rate30 ? 3 : 0));
      }
    }
    return cells;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cached = ref.watch(habitsProvider).where((h) => h.id == habitId).firstOrNull;
    final detailAsync = ref.watch(habitDetailProvider(habitId));
    final error = detailAsync.error;
    void goBack() => context.canPop() ? context.pop() : context.go(Routes.habits);

    if (error is ApiException && error.statusCode == 404) {
      return ScreenScroll(children: [
        const BackHeader(title: 'Habit', fallbackRoute: Routes.habits),
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(error.message, style: AppText.bodyMedium),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: goBack, child: const Text('Back to habits')),
          ]),
        ),
      ]);
    }

    final habit = cached ?? detailAsync.asData?.value;
    if (habit == null) {
      return ScreenScroll(children: [
        const BackHeader(title: 'Habit', fallbackRoute: Routes.habits),
        if (detailAsync.isLoading)
          const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
        else if (error != null) ...[
          NoticeCard(colors: StatusColors.danger, text: '$error'),
          OutlinedButton(
            onPressed: () => ref.invalidate(habitDetailProvider(habitId)),
            child: const Text('Try again'),
          ),
        ] else
          AppCard(child: Text('This habit no longer exists.', style: AppText.caption)),
      ]);
    }
    final now = ref.watch(clockProvider)();
    final doneToday = (ref.watch(todayLogsProvider)[habit.id] ?? 0) >= habit.target;
    final streak = habit.streakWith(doneToday: doneToday);
    final best = streak > habit.bestStreak ? streak : habit.bestStreak;
    final mood = ref
        .watch(insightsProvider)
        .insight
        .moodByHabit
        .where((m) => m.habitId == habit.id)
        .firstOrNull;

    Future<void> confirmDelete() async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
          title: Text('Delete “${habit.name}”?', style: AppText.heading),
          content: Text('This removes the habit and all of its history. To keep the history, archive it instead.',
              style: AppText.custom(14, FontWeight.w500, color: AppColors.muted, height: 1.4)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel', style: AppText.body)),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text('Delete', style: AppText.custom(15, FontWeight.w700, color: AppColors.expenseText)),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
      final error = await ref.read(habitsProvider.notifier).delete(habit.id);
      if (!context.mounted) return;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      } else {
        goBack();
      }
    }

    Future<void> refreshDetail() async {
      ref.invalidate(habitDetailProvider(habitId));
      try {
        await ref.read(habitDetailProvider(habitId).future);
      } catch (_) {}
    }

    Future<void> archive() async {
      final wasArchived = habit.archived;
      final error = await ref.read(habitsProvider.notifier).setArchived(habit.id, archived: !wasArchived);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error ?? (wasArchived ? 'Habit restored' : 'Habit archived. History is kept.')),
      ));
    }

    return ScreenScroll(
      onRefresh: refreshDetail,
      children: [
        BackHeader(
          title: habit.name,
          fallbackRoute: Routes.habits,
          trailing: HeaderButton(
            width: null,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            semanticLabel: 'Edit habit',
            onTap: () => context.push(Routes.habitEdit(habit.id)),
            child: Text('Edit', style: AppText.custom(14, FontWeight.w700)),
          ),
        ),
        if (detailAsync.isLoading)
          const LinearProgressIndicator(minHeight: 3, color: AppColors.ink, backgroundColor: AppColors.lineSoft),
        if (error != null) ...[
          NoticeCard(colors: StatusColors.noticeWarning, text: 'Showing cached data. $error'),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: () => ref.invalidate(habitDetailProvider(habitId)), child: const Text('Retry')),
          ),
        ],
        if (habit.archived)
          const NoticeCard(
            colors: StatusColors.waiting,
            icon: AppIcons.archive,
            text: 'This habit is archived. Unarchive it anytime to resume tracking.',
          ),
        HeroCard(
          child: Row(
            children: [
              IconTile(icon: habit.iconSvg, palette: habit.palette, size: 52, iconSize: 26, radius: 16),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const AppIcon(AppIcons.flame, size: 20, strokeWidth: 2, color: AppColors.streak),
                        const SizedBox(width: 6),
                        Text('$streak days',
                            style: AppText.tabular(
                                AppText.custom(24, FontWeight.w800, color: AppColors.textOnInk, ls: -0.48))),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Current streak · best $best',
                        style: AppText.custom(13, FontWeight.w500, color: AppColors.mutedOnInk)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(child: _Stat('${(habit.rate30 * 100).round()}%', 'done, 30 days')),
            const SizedBox(width: 8),
            Expanded(child: _Stat('$best', 'best streak')),
            const SizedBox(width: 8),
            Expanded(child: _Stat(habit.schedule.label, 'schedule', small: true)),
          ],
        ),
        AppCard(
          title: 'Last 12 weeks',
          titleStyle: AppText.headingSm,
          titleGap: 0,
          gap: 12,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Heatmap(cells: _cells(habit, doneToday, now), semanticLabel: '${habit.name}, last 12 weeks'),
        ),
        if (mood != null)
          AppCard(
            title: 'Mood on ${habit.name.toLowerCase()} days',
            titleStyle: AppText.headingSm,
            titleGap: 0,
            gap: 8,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Text(
              '${mood.diff >= 0 ? '+' : '−'}${mood.diff.abs().toStringAsFixed(1)} · '
              'average mood ${mood.done.toStringAsFixed(1)} when done vs ${mood.missed.toStringAsFixed(1)} when skipped.',
              style: AppText.custom(13, FontWeight.w500, color: AppColors.muted, height: 1.45),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(onPressed: archive, child: Text(habit.archived ? 'Unarchive' : 'Archive')),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: confirmDelete,
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.expenseText),
                child: const Text('Delete'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {this.small = false});

  final String value;
  final String label;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 28,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.tabular(AppText.custom(small ? 15 : 22, FontWeight.w800, ls: small ? 0 : -0.44))),
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: AppText.captionStrong),
        ],
      ),
    );
  }
}

