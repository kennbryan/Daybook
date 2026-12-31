import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/service/notification_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/icon_tile.dart';
import '../data/habit.dart';
import '../data/habit_timer.dart';
import '../providers/habit_timer_provider.dart';
import '../providers/habits_providers.dart';
import 'habit_visuals.dart';

/// A minutes habit as it stands this second.
class HabitTimerView {
  const HabitTimerView({required this.minutes, required this.left, required this.running, required this.started, required this.done});

  /// Minutes done today, including the timer's.
  final int minutes;
  final Duration left;
  final bool running;

  /// Running or paused.
  final bool started;
  final bool done;
}

/// Rebuilds [builder] every second while the habit's timer runs.
class HabitTimerBuilder extends ConsumerStatefulWidget {
  const HabitTimerBuilder({super.key, required this.habit, required this.builder});

  final Habit habit;
  final Widget Function(BuildContext context, HabitTimerView view) builder;

  @override
  ConsumerState<HabitTimerBuilder> createState() => _HabitTimerBuilderState();
}

class _HabitTimerBuilderState extends ConsumerState<HabitTimerBuilder> {
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(habitTimerProvider);
    ref.watch(todayProvider);
    final habit = widget.habit;
    final logged = ref.watch(todayLogsProvider.select((logs) => logs[habit.id] ?? 0));
    final timer = ref.read(habitTimerProvider.notifier).timerFor(habit.id);
    final now = ref.read(clockProvider)();
    final running = timer?.running ?? false;
    final left = timer?.leftAt(now, habit.target) ?? Duration(minutes: math.max(0, habit.target - logged));

    _tick?.cancel();
    if (running && left > Duration.zero) {
      // Wake just after the shown second changes.
      final part = left.inMilliseconds % 1000;
      _tick = Timer(Duration(milliseconds: (part == 0 ? 1000 : part) + 5), () => setState(() {}));
    }
    return widget.builder(
      context,
      HabitTimerView(
        minutes: timer?.minutesAt(now, habit.target) ?? math.min(logged, habit.target),
        left: left,
        running: running,
        started: timer != null,
        done: timer == null && logged >= habit.target,
      ),
    );
  }
}

/// "8/20 min" with a play button; the time left with a pause button while running.
class HabitTimerControl extends ConsumerWidget {
  const HabitTimerControl({super.key, required this.habit, required this.view});

  final Habit habit;
  final HabitTimerView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open() => showHabitTimer(context, habit.id);

    Future<void> press() async {
      HapticFeedback.lightImpact().ignore();
      if (view.done) return open();
      final timer = ref.read(habitTimerProvider.notifier);
      final messenger = ScaffoldMessenger.of(context);
      final action = view.running ? timer.pause() : timer.start(habit);
      // The first start shows the full timer; later taps just pause and resume.
      if (!view.started) open();
      final error = await action;
      if (error != null) messenger.showSnackBar(SnackBar(content: Text(error)));
    }

    final (icon, color, back, label) = view.done
        ? (AppIcons.check, AppColors.accentInk, AppColors.accent, '${habit.name} is done. Open timer')
        : view.running
            ? (AppIcons.pause, AppColors.accent, AppColors.ink, 'Pause timer: ${habit.name}')
            : (AppIcons.play, AppColors.ink, AppColors.bg, '${view.started ? 'Resume' : 'Start'} timer: ${habit.name}');

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: view.running
              ? '${habit.name}: ${formatCountdown(view.left)} left. Open timer'
              : '${habit.name}: ${view.minutes} of ${habit.target} minutes. Open timer',
          excludeSemantics: true,
          onTap: open,
          child: GestureDetector(
            onTap: open,
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              height: 44,
              child: Align(
                widthFactor: 1,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4, right: 8),
                  child: Text(
                    view.running ? formatCountdown(view.left) : '${view.minutes}/${habit.target} min',
                    style: AppText.tabular(AppText.custom(13, FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ),
        ),
        Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          onTap: press,
          child: GestureDetector(
            onTap: press,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: back, borderRadius: BorderRadius.circular(AppRadius.button)),
              child: AppIcon(icon, size: 20, strokeWidth: 2.5, color: color),
            ),
          ),
        ),
      ],
    );
  }
}

/// The full timer. It keeps running when the sheet is closed.
Future<void> showHabitTimer(BuildContext context, String habitId) => showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _TimerSheet(habitId),
    );

class _TimerSheet extends ConsumerStatefulWidget {
  const _TimerSheet(this.habitId);

  final String habitId;

  @override
  ConsumerState<_TimerSheet> createState() => _TimerSheetState();
}

class _TimerSheetState extends ConsumerState<_TimerSheet> {
  static const _step = 5;

  /// Shown here because a snackbar would be behind the sheet.
  String? _error;

  Future<void> _run(Future<String?> action) async {
    HapticFeedback.lightImpact().ignore();
    final error = await action;
    if (mounted) setState(() => _error = error);
  }

  Future<void> _allowOnTime() async {
    try {
      await ref.read(timerAlertsProvider)?.askToAlertOnTime();
    } catch (_) {}
    if (!mounted) return;
    ref.invalidate(timerAlertsOnTimeProvider);
    ref.read(habitTimerProvider.notifier).refreshAlert();
  }

  @override
  Widget build(BuildContext context) {
    final habit = ref.watch(habitsProvider.select((all) => all.where((h) => h.id == widget.habitId).firstOrNull));
    if (habit == null) return const SizedBox(height: 80);
    final onTime = ref.watch(timerAlertsOnTimeProvider).value ?? true;
    final timer = ref.read(habitTimerProvider.notifier);

    return HabitTimerBuilder(
      habit: habit,
      builder: (context, view) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                IconTile(icon: habit.iconSvg, palette: habit.palette, size: 44, iconSize: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(habit.name, style: AppText.heading, maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text('${view.minutes} of ${habit.target} min today', style: AppText.tabular(AppText.label)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Center(child: _TimerRing(habit: habit, view: view)),
            const SizedBox(height: 24),
            if (view.done)
              FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close'))
            else
              FilledButton(
                onPressed: () => _run(view.running ? timer.pause() : timer.start(habit)),
                style: view.running
                    ? FilledButton.styleFrom(backgroundColor: AppColors.ink, foregroundColor: AppColors.textOnInk)
                    : null,
                child: Text(view.running ? 'Pause' : view.started ? 'Resume' : 'Start'),
              ),
            if (_error case final error?) ...[
              const SizedBox(height: 10),
              Text(error,
                  textAlign: TextAlign.center,
                  style: AppText.custom(13, FontWeight.w600, color: AppColors.expenseText)),
            ],
            const SizedBox(height: 18),
            Text(view.done ? 'Not right?' : 'Did some without the timer?', style: AppText.label),
            const SizedBox(height: 8),
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: view.minutes > 0 ? () => _run(timer.adjust(habit, -_step)) : null,
                    child: const Text('−$_step min', semanticsLabel: 'Take off $_step minutes'),
                  ),
                ),
                if (view.done)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _run(timer.reset(habit)),
                      child: const Text('Start over'),
                    ),
                  )
                else ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _run(timer.adjust(habit, _step)),
                      child: const Text('+$_step min', semanticsLabel: 'Add $_step minutes'),
                    ),
                  ),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _run(timer.adjust(habit, habit.target)),
                      child: const Text('All done'),
                    ),
                  ),
                ],
              ],
            ),
            if (!onTime && !view.done) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _allowOnTime,
                child: Text(
                  'Your phone may ring late. Tap to allow on-time alerts.',
                  textAlign: TextAlign.center,
                  style: AppText.captionStrong.copyWith(decoration: TextDecoration.underline),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TimerRing extends StatelessWidget {
  const _TimerRing({required this.habit, required this.view});

  final Habit habit;
  final HabitTimerView view;

  @override
  Widget build(BuildContext context) {
    final value = view.done ? 1.0 : 1 - view.left.inMilliseconds / Duration(minutes: habit.target).inMilliseconds;
    final caption = view.done
        ? '${habit.target} min today. Nice work!'
        : view.running
            ? 'left'
            : view.started
                ? 'paused'
                : 'to go';
    return Semantics(
      label: view.done ? caption : '${formatCountdown(view.left)} $caption',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 212,
        child: CustomPaint(
          painter: _TimerRingPainter(value.clamp(0, 1), habit.palette),
          child: Padding(
            padding: const EdgeInsets.all(34),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (view.done)
                    AppIcon(AppIcons.check, size: 60, strokeWidth: 2.6, color: habit.palette.fg)
                  else
                    Text(formatCountdown(view.left),
                        style: AppText.tabular(AppText.custom(44, FontWeight.w800, ls: -1.2))),
                  const SizedBox(height: 2),
                  Text(caption, style: AppText.label),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TimerRingPainter extends CustomPainter {
  _TimerRingPainter(this.value, this.palette);

  final double value;
  final HabitPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawOval(rect, paint..color = palette.bg);
    if (value > 0) canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * value, false, paint..color = palette.fg);
  }

  @override
  bool shouldRepaint(_TimerRingPainter old) => old.value != value || old.palette != palette;
}
