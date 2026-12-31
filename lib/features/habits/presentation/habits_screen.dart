import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/heatmap.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../../core/widgets/notice_card.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/tag_chip.dart';
import '../../../core/widgets/week_dots.dart';
import '../data/habit.dart';
import '../providers/habits_providers.dart';
import 'habit_visuals.dart';

class HabitsScreen extends ConsumerStatefulWidget {
  const HabitsScreen({super.key});

  @override
  ConsumerState<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends ConsumerState<HabitsScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => ref.read(habitListProvider.notifier).setQuery(text));
    setState(() {});
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchCtrl.clear();
    ref.read(habitListProvider.notifier).setQuery('');
    setState(() {});
  }

  Future<void> _refresh() => Future.wait([
        ref.read(habitsProvider.notifier).refresh(),
        ref.read(habitListProvider.notifier).refresh(),
      ]);

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(todayProvider);
    final overview = ref.watch(habitsOverviewProvider);
    final progress = ref.watch(todayProgressProvider);
    final listState = ref.watch(habitListProvider);
    final listCtrl = ref.read(habitListProvider.notifier);
    final filter = listState.filter;
    final habits = listState.habits;
    final logs = ref.watch(todayLogsProvider);

    final start = addDays(now, 1 - now.weekday - 7 * 11);
    final range = '${DateFormat('MMM').format(start)} – ${DateFormat('MMM').format(now)}';

    return ScreenScroll(
      onRefresh: _refresh,
      children: [
        Row(
          children: [
            Expanded(child: Semantics(header: true, child: Text('Habits', style: AppText.title))),
            HeaderButton(
              dark: true,
              width: null,
              semanticLabel: 'New habit',
              padding: const EdgeInsets.symmetric(horizontal: 16),
              onTap: () => context.push(Routes.habitNew),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppIcon(AppIcons.plus, size: 18, strokeWidth: 2.2, color: AppColors.surface),
                  const SizedBox(width: 8),
                  Text('New habit', style: AppText.custom(14, FontWeight.w700, color: AppColors.surface)),
                ],
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(child: _StatTile(AppIcons.habits, HabitPalette.mint, '${(overview.rate30 * 100).round()}%', 'done, 30 days')),
            const SizedBox(width: 8),
            Expanded(child: _StatTile(AppIcons.sparkle, HabitPalette.lemon, '${overview.perfectDays}', 'perfect days')),
            const SizedBox(width: 8),
            Expanded(child: _StatTile(AppIcons.flame, HabitPalette.peach, '${overview.bestStreak}', 'best streak')),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _searchCtrl,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              style: AppText.bodyMedium,
              decoration: InputDecoration(
                hintText: 'Search habits…',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                prefixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 12, right: 6),
                  child: AppIcon(AppIcons.search, size: 17, color: AppColors.muted),
                ),
                suffixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                suffixIcon: _searchCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        visualDensity: VisualDensity.compact,
                        onPressed: _clearSearch,
                        icon: const AppIcon(AppIcons.close, size: 16, color: AppColors.muted),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 6,
                children: [
                  TagChip(label: 'All', selected: !filter.archivedOnly && filter.type == null, onTap: () => listCtrl.setType(null)),
                  TagChip(label: 'Check', selected: !filter.archivedOnly && filter.type == HabitType.check, onTap: () => listCtrl.setType(HabitType.check)),
                  TagChip(label: 'Count', selected: !filter.archivedOnly && filter.type == HabitType.count, onTap: () => listCtrl.setType(HabitType.count)),
                  TagChip(label: 'Minutes', selected: !filter.archivedOnly && filter.type == HabitType.duration, onTap: () => listCtrl.setType(HabitType.duration)),
                  TagChip(label: 'Archived', selected: filter.archivedOnly, onTap: () => listCtrl.setArchivedOnly(!filter.archivedOnly)),
                ],
              ),
            ),
          ],
        ),
        Semantics(
          label: 'Your habits',
          container: true,
          child: AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: _buildList(listState, habits, logs),
          ),
        ),
        Semantics(
          label: 'Consistency, last 12 weeks',
          container: true,
          child: AppCard(
            title: 'Last 12 weeks',
            titleStyle: AppText.headingSm,
            trailing: Text(range, style: AppText.captionStrong),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            titleGap: 0,
            gap: 12,
            child: Heatmap(
              cells: HeatCell.weeks(overview.pastLevels, HeatCell.levelFor(progress.ratio)),
              semanticLabel: 'Heatmap of daily habit completion over the last 12 weeks',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildList(HabitListState state, List<Habit> habits, Map<String, int> logs) {
    final ctrl = ref.read(habitListProvider.notifier);
    if (state.loading && habits.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))),
      );
    }
    if (state.error != null && habits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          NoticeCard(colors: StatusColors.danger, text: state.error!),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: ctrl.refresh, child: const Text('Try again')),
        ]),
      );
    }
    if (habits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            state.filter.isDefault ? 'No habits yet. Start with one small thing.' : 'No habits match your filter.',
            style: AppText.caption,
          ),
          if (state.filter.isDefault) ...[
            const SizedBox(height: 10),
            OutlinedButton(onPressed: () => context.push(Routes.habitNew), child: const Text('Add your first habit')),
          ] else ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                _debounce?.cancel();
                _searchCtrl.clear();
                ctrl.clearFilters();
                setState(() {});
              },
              child: const Text('Clear filters'),
            ),
          ],
        ]),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.loading)
          const LinearProgressIndicator(minHeight: 2.5, color: AppColors.ink, backgroundColor: AppColors.lineSoft),
        if (state.error != null) NoticeCard(colors: StatusColors.noticeWarning, text: state.error!),
        ListView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: habits.length,
          itemBuilder: (_, i) => _HabitListRow(
            habit: habits[i],
            doneToday: (logs[habits[i].id] ?? 0) >= habits[i].target,
            divider: i > 0,
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile(this.icon, this.palette, this.value, this.label);

  final String icon;
  final HabitPalette palette;
  final String value;
  final String label;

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
          IconTile(icon: icon, palette: palette, size: 28, iconSize: 16, radius: 9),
          const SizedBox(height: 8),
          Text(value, style: AppText.tabular(AppText.custom(22, FontWeight.w800, ls: -0.44))),
          const SizedBox(height: 2),
          Text(label, style: AppText.captionStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

class _HabitListRow extends StatelessWidget {
  const _HabitListRow({required this.habit, required this.doneToday, required this.divider});

  final Habit habit;
  final bool doneToday;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final week = <DotState>[
      for (final h in habit.history) h == true ? DotState.done : DotState.missed,
      if (doneToday) DotState.done else DotState.pending,
    ];
    final streak = habit.streakWith(doneToday: doneToday);

    final doneDays = week.where((d) => d == DotState.done).length;
    return Semantics(
      container: true,
      button: true,
      label: '${habit.name}, $streak-day streak',
      hint: '${habit.scheduleText}. Done $doneDays of the last 7 days',
      excludeSemantics: true,
      onTap: () => context.push(Routes.habitDetail(habit.id)),
      child: GestureDetector(
        onTap: () => context.push(Routes.habitDetail(habit.id)),
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            border: divider ? const Border(top: BorderSide(color: AppColors.lineSoft)) : null,
          ),
          child: Row(
            children: [
              IconTile(icon: habit.iconSvg, palette: habit.palette),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text(habit.name,
                              style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 8),
                        if (habit.archived)
                          const StatusPill(text: 'Archived', colors: StatusColors.waiting)
                        else
                          Text(habit.scheduleText, style: AppText.caption),
                      ],
                    ),
                    const SizedBox(height: 5),
                    WeekDots(days: week),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 40),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const AppIcon(AppIcons.flame, size: 16, strokeWidth: 2, color: AppColors.streak),
                    const SizedBox(width: 3),
                    Text('$streak', style: AppText.tabular(AppText.custom(16, FontWeight.w800))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
