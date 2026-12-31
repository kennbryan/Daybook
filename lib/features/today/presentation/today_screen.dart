import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/check_button.dart';
import '../../../core/widgets/count_stepper.dart';
import '../../../core/widgets/habit_row.dart';
import '../../../core/widgets/hero_card.dart';
import '../../../core/widgets/mood_face.dart';
import '../../../core/widgets/progress_ring.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../../../core/widgets/week_strip.dart';
import '../../check_in/providers/check_in_providers.dart';
import '../../habits/data/habit.dart';
import '../../habits/presentation/habit_timer.dart';
import '../../habits/presentation/habit_visuals.dart';
import '../../habits/providers/habits_providers.dart';
import '../../profile/data/profile.dart';
import '../../quotes/presentation/quote_card.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(nowProvider);
    final user = ref.watch(currentUserProvider);

    return ScreenScroll(
      onRefresh: () => ref.read(habitsProvider.notifier).refresh(),
      children: [
        _Header(now: now, user: user),
        const _CheckInCard(),
        _ProgressHero(now: now),
        const _HabitsCard(),
        const QuoteOfTheDayCard(),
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
                  [Fmt.greeting(now), if (user.firstName.isNotEmpty) user.firstName].join(', '),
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
          label: user.firstName.isEmpty ? 'Your profile' : "${user.firstName}'s profile",
          excludeSemantics: true,
          onTap: () => context.go(Routes.profile),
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
              child: user.initial.isEmpty
                  ? const AppIcon(AppIcons.user, size: 20, color: AppColors.accentInk)
                  : Text(user.initial, style: AppText.custom(17, FontWeight.w800, color: AppColors.accentInk)),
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
    final past = ref.watch(habitsOverviewProvider).pastWeekRatios;
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final today = dateOnly(now);
    final days = <WeekStripDay>[
      for (var i = 6; i >= 1; i--)
        () {
          final d = addDays(today, -i);
          return WeekStripDay(
            label: letters[d.weekday - 1],
            day: d.day,
            ratio: past[6 - i],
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
    final now = ref.watch(todayProvider);
    final habits = ref.watch(activeHabitsProvider).where((h) => h.schedule.isScheduledOn(now)).toList();
    final logs = ref.watch(todayLogsProvider);
    final ctrl = ref.read(todayLogsProvider.notifier);

    Future<void> run(Future<String?> action) async {
      HapticFeedback.lightImpact().ignore();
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
                  _ => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Nothing scheduled today. Small habits are the easiest to keep.', style: AppText.label),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => context.push(Routes.habitNew),
                          child: const Text('Add a habit'),
                        ),
                      ],
                    ),
                },
              )
            : Column(
                children: [
                  for (final h in habits)
                    () {
                      final value = logs[h.id] ?? 0;
                      final done = value >= h.target;
                      HabitRow row({required double? progress, required Widget trailing}) => HabitRow(
                            key: ValueKey(h.id),
                            icon: h.iconSvg,
                            palette: h.palette,
                            name: h.name,
                            streakText: '${h.streakWith(doneToday: done)}-day streak',
                            onTap: () => context.push(Routes.habitDetail(h.id)),
                            progress: progress,
                            trailing: trailing,
                          );
                      return switch (h.type) {
                        HabitType.check => row(
                            progress: null,
                            trailing: CheckButton(done: done, habitName: h.name, onTap: () => run(ctrl.toggle(h))),
                          ),
                        HabitType.count => row(
                            progress: value / h.target,
                            trailing: CountStepper(
                              value: value,
                              target: h.target,
                              unitLabel: _singular(h.unit),
                              onIncrement: () => run(ctrl.increment(h)),
                            ),
                          ),
                        HabitType.duration => HabitTimerBuilder(
                            key: ValueKey(h.id),
                            habit: h,
                            builder: (_, view) => row(
                              progress: view.minutes / h.target,
                              trailing: HabitTimerControl(habit: h, view: view),
                            ),
                          ),
                      };
                    }(),
                ],
              ),
      ),
    );
  }
}

/// The 30-second check-in, right under the date.
class _CheckInCard extends ConsumerWidget {
  const _CheckInCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journal = ref.watch(todayJournalProvider);
    void open([int? mood]) => context.push(Routes.checkIn(mood: mood));

    return Semantics(
      container: true,
      button: true,
      label: 'Daily check-in',
      onTap: open,
      child: GestureDetector(
        onTap: open,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: journal == null ? _ask(open) : _done(journal.mood),
        ),
      ),
    );
  }

  Widget _ask(void Function(int mood) open) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('How was today?', style: AppText.custom(17, FontWeight.w800, color: AppColors.accentInk)),
              ),
              Text('30-second check-in', style: AppText.custom(12, FontWeight.w700, color: AppColors.accentInkSoft)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var mood = 1; mood <= 5; mood++)
                Semantics(
                  button: true,
                  label: 'Check in: ${AppColors.moodLabels[mood - 1]}',
                  excludeSemantics: true,
                  onTap: () => open(mood),
                  child: GestureDetector(
                    onTap: () => open(mood),
                    child: Column(
                      children: [
                        MoodFace(mood: mood, size: 46),
                        const SizedBox(height: 5),
                        Text(AppColors.moodLabels[mood - 1],
                            style: AppText.custom(11, FontWeight.w700, color: AppColors.accentInkSoft)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      );

  Widget _done(int mood) => Row(
        children: [
          MoodFace(mood: mood, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Checked in', style: AppText.custom(16, FontWeight.w800, color: AppColors.accentInk)),
                const SizedBox(height: 2),
                Text('Mood: ${AppColors.moodLabels[mood - 1]} · tap to edit',
                    style: AppText.custom(12, FontWeight.w700, color: AppColors.accentInkSoft)),
              ],
            ),
          ),
          const AppIcon(AppIcons.chevronRight, size: 18, strokeWidth: 2.2, color: AppColors.accentInk),
        ],
      );
}
