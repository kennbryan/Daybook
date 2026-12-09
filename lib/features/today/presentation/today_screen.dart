import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/check_button.dart';
import '../../../core/widgets/count_stepper.dart';
import '../../../core/widgets/habit_row.dart';
import '../../../core/widgets/hero_card.dart';
import '../../../core/widgets/progress_ring.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../../../core/widgets/week_strip.dart';
import '../../check_in/providers/check_in_providers.dart';
import '../../habits/data/habit.dart';
import '../../habits/data/habits_sample_data.dart';
import '../../habits/presentation/habit_visuals.dart';
import '../../habits/providers/habits_providers.dart';
import '../../profile/data/profile.dart';
import '../../quotes/presentation/quote_card.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final user = ref.watch(currentUserProvider);

    return ScreenScroll(
      onRefresh: () => ref.read(habitsProvider.notifier).refresh(),
      children: [
        _Header(now: now, user: user),
        _ProgressHero(now: now),
        const QuoteOfTheDayCard(),
        const _HabitsCard(),
        const _Tiles(),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.now, required this.user});

  final DateTime now;
  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(Fmt.longDay(now), style: AppText.custom(13, FontWeight.w500, color: AppColors.muted)),
              const SizedBox(height: 2),
              Semantics(
                header: true,
                child: Text(
                  '${Fmt.greeting(now)}, ${user.firstName}',
                  style: AppText.titleSm,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Semantics(
          button: true,
          label: "${user.firstName}'s profile",
          excludeSemantics: true,
          child: GestureDetector(
            onTap: () => context.go(Routes.profile),
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(user.initial,
                  style: AppText.custom(17, FontWeight.w800, color: AppColors.accentInk)),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProgressHero extends ConsumerWidget {
  const _ProgressHero({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(todayProgressProvider);
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final today = DateTime(now.year, now.month, now.day);
    final days = <WeekStripDay>[
      for (var i = 6; i >= 1; i--)
        () {
          final d = today.subtract(Duration(days: i));
          return WeekStripDay(
            label: letters[d.weekday - 1],
            day: d.day,
            ratio: HabitsSampleData.pastWeekRatios[6 - i],
          );
        }(),
      WeekStripDay(label: letters[today.weekday - 1], day: today.day, ratio: p.ratio, isToday: true),
    ];

    return Semantics(
      label: "Today's progress",
      container: true,
      child: HeroCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ProgressRing(value: p.ratio, semanticLabel: '${p.done} of ${p.total} habits done'),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${p.done} of ${p.total} done',
                        style: AppText.tabular(AppText.custom(24, FontWeight.w800,
                            color: AppColors.textOnInk, ls: -0.48)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        p.perfect
                            ? 'Perfect day. Nice work!'
                            : p.total == 0
                                ? 'Nothing scheduled today'
                                : '${p.left} more for a perfect day',
                        style: AppText.custom(13, FontWeight.w500, color: AppColors.mutedOnInk),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            WeekStrip(days: days),
          ],
        ),
      ),
    );
  }
}

class _HabitsCard extends ConsumerWidget {
  const _HabitsCard();

  static String _singular(String? unit) {
    if (unit == null || unit.isEmpty) return 'step';
    if (unit.endsWith('sses')) return unit.substring(0, unit.length - 2);
    if (unit.endsWith('s')) return unit.substring(0, unit.length - 1);
    return unit;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final habits = ref.watch(activeHabitsProvider).where((h) => h.schedule.isScheduledOn(now)).toList();
    final logs = ref.watch(todayLogsProvider);
    final ctrl = ref.read(todayLogsProvider.notifier);

    Future<void> run(Future<String?> action) async {
      final error = await action;
      if (error != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      }
    }

    return Semantics(
      label: "Today's habits",
      container: true,
      child: AppCard(
        title: "Today's habits",
        actionText: 'All habits',
        onAction: () => context.go(Routes.habits),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: habits.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: switch (ref.watch(habitsLoadProvider)) {
                  AsyncLoading() => Text('Loading today…', style: AppText.caption),
                  AsyncError(:final error) => GestureDetector(
                      onTap: () => ref.read(habitsProvider.notifier).refresh(),
                      child: Text(
                        '${error is ApiException ? error.message : "Couldn't load today."} Tap to retry.',
                        style: AppText.caption.copyWith(color: AppColors.expenseText),
                      ),
                    ),
                  _ => Text('No habits scheduled today. Add one with +.', style: AppText.caption),
                },
              )
            : Column(
                children: [
                  for (final h in habits)
                    () {
                      final value = logs[h.id] ?? 0;
                      final done = value >= h.target;
                      return HabitRow(
                        key: ValueKey(h.id),
                        icon: h.iconSvg,
                        palette: h.palette,
                        name: h.name,
                        streakText: '${h.streakWith(doneToday: done)}-day streak',
                        onTap: () => context.push(Routes.habitDetail(h.id)),
                        trailing: h.type == HabitType.check
                            ? CheckButton(
                                done: done,
                                habitName: h.name,
                                onTap: () => run(ctrl.toggle(h)),
                              )
                            : CountStepper(
                                value: value,
                                target: h.target,
                                unitLabel: _singular(h.unit),
                                onIncrement: () => run(ctrl.increment(h)),
                              ),
                      );
                    }(),
                ],
              ),
      ),
    );
  }
}

class _Tiles extends ConsumerWidget {
  const _Tiles();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journal = ref.watch(todayJournalProvider);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Tile(
              onTap: () => context.push(Routes.checkIn()),
              semanticLabel: 'Daily check-in',
              background: AppColors.accent,
              children: [
                Text('30-second check-in',
                    style: AppText.custom(12, FontWeight.w700, color: AppColors.accentInkSoft)),
                Text(journal == null ? 'How was today?' : 'Checked in',
                    style: AppText.custom(16, FontWeight.w800, color: AppColors.accentInk)),
                Text(
                  journal == null
                      ? 'Not done yet'
                      : 'Mood: ${AppColors.moodLabels[journal.mood - 1]} · tap to edit',
                  style: AppText.custom(11, FontWeight.w700, color: AppColors.accentInkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.onTap,
    required this.semanticLabel,
    required this.background,
    required this.children,
  });

  final VoidCallback onTap;
  final String semanticLabel;
  final Color background;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(AppRadius.smallCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 4),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
