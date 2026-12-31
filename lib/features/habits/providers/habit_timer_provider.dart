import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/daybook_store.dart';
import '../../../core/service/notification_service.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/format.dart';
import '../data/habit.dart';
import '../data/habit_timer.dart';
import 'habits_providers.dart';

/// The one timer that is running or paused. Its minutes go into the habit's log
/// when it is paused, when the goal is reached and when another timer starts.
class HabitTimerController extends Notifier<HabitTimer?> {
  static const _retry = Duration(seconds: 30);

  /// Later than this the phone has already shown its own notification.
  static const _late = Duration(seconds: 5);

  DaybookStore? _store;
  Timer? _goal;
  int? _target;
  Future<void> _alerts = Future.value();

  DateTime get _now => ref.read(clockProvider)();
  String get _today => dayKey(ref.read(todayProvider));
  TodayLogsController get _logs => ref.read(todayLogsProvider.notifier);

  @override
  HabitTimer? build() {
    _store = ref.watch(activeStoreProvider);
    ref.onDispose(() => _goal?.cancel());
    ref.listen(habitsProvider, (_, _) => _habitsChanged());

    final saved = _store?.timer;
    final timer = saved != null &&
            (saved.running || saved.day == _today) &&
            _usable(ref.read(habitsProvider).where((h) => h.id == saved.habitId).firstOrNull)
        ? saved
        : null;
    _arm(timer);
    return timer;
  }

  static bool _usable(Habit? h) => h != null && !h.archived && h.type == HabitType.duration;

  Habit? _habit(HabitTimer t) => ref.read(habitsProvider.notifier).byId(t.habitId);

  /// This habit's timer, unless it was left paused on an earlier day.
  HabitTimer? timerFor(String habitId) {
    final t = state;
    return t != null && t.habitId == habitId && (t.running || t.day == _today) ? t : null;
  }

  /// Starts or resumes. A timer running for another habit is saved first.
  Future<String?> start(Habit habit) async {
    final current = timerFor(habit.id);
    final logged = _logs.valueOf(habit.id);
    if ((current?.running ?? false) || logged >= habit.target) return null;
    final now = _now;
    final other = state;
    _set(current == null
        ? HabitTimer(habitId: habit.id, day: _today, base: logged, startedAt: now)
        // The log may have changed since the pause, for example on another phone.
        : current.resumedAt(now, base: logged - current.elapsed.inMinutes));
    if (other == null || !other.running) return null;
    return _save(other.pausedAt(now));
  }

  /// Pauses and saves the minutes so far. If saving fails the timer runs on.
  Future<String?> pause() async {
    final t = state;
    final habit = t == null ? null : _habit(t);
    if (t == null || !t.running || habit == null) return null;
    final now = _now;
    if (t.leftAt(now, habit.target) == Duration.zero) return _complete();
    final paused = t.pausedAt(now);
    _set(paused);
    final error = await _save(paused);
    if (error != null && ref.mounted && state == paused) _set(t);
    return error;
  }

  /// Adds minutes done without the timer, or takes some off.
  Future<String?> adjust(Habit habit, int minutes) async {
    final t = timerFor(habit.id);
    final before = t?.minutesAt(_now, habit.target) ?? _logs.valueOf(habit.id);
    final after = (before + minutes).clamp(0, habit.target);
    if (after == before) return null;
    final changed = t == null || after >= habit.target ? null : t.withBase(t.base + after - before);
    if (t != null) _set(changed);
    final error = await _logs.setValue(habit, after, day: t?.day);
    if (error != null && t != null && ref.mounted && state == changed) _set(t);
    return error;
  }

  /// Drops the timer and today's minutes.
  Future<String?> reset(Habit habit) async {
    if (timerFor(habit.id) != null) _set(null);
    return _logs.setValue(habit, 0);
  }

  /// Schedules the notification again, after the user allowed exact alarms.
  void refreshAlert() => _arm(state);

  Future<String?> _save(HabitTimer t) async {
    final habit = _habit(t);
    if (habit == null) return null;
    final minutes = t.minutesAt(_now, habit.target);
    if (t.day == _today && minutes == _logs.valueOf(habit.id)) return null;
    return _logs.setValue(habit, minutes, day: t.day);
  }

  Future<String?> _complete() async {
    final t = state;
    final habit = t == null ? null : _habit(t);
    if (t == null || !t.running || habit == null) return null;
    final now = _now;
    final left = t.leftAt(now, habit.target);
    // The phone's clock was changed while the timer ran.
    if (left > Duration.zero) {
      _arm(t);
      return null;
    }
    final overdue = t.elapsedAt(now) - Duration(minutes: habit.target - t.base);
    _goal?.cancel();
    state = null;
    final error = await _logs.setValue(habit, habit.target, day: t.day);
    if (!ref.mounted) return error;
    if (error != null) {
      if (state == null) {
        state = t;
        _goal = Timer(_retry, _complete);
      }
      return error;
    }
    // Another timer may have started while this one was saved.
    if (state == null) {
      _keep(null);
      _alert((a) => a.timerDone(habit: habit.name, minutes: habit.target, late: overdue > _late));
    }
    return null;
  }

  void _habitsChanged() {
    final t = state;
    if (t == null) return;
    final habit = _habit(t);
    if (!_usable(habit)) {
      _set(null);
      if (habit != null && t.running) unawaited(_save(t.pausedAt(_now)));
    } else if (habit!.target != _target) {
      _arm(t);
    }
  }

  void _set(HabitTimer? next) {
    state = next;
    _keep(next);
    _arm(next);
  }

  void _keep(HabitTimer? t) => _store?.saveTimer(t).ignore();

  /// Sets the end of the timer in the app and on the phone.
  void _arm(HabitTimer? t) {
    _goal?.cancel();
    _goal = null;
    final habit = t == null ? null : ref.read(habitsProvider).where((h) => h.id == t.habitId).firstOrNull;
    _target = habit?.target;
    if (t == null || habit == null || !t.running) {
      _alert((a) => a.timerStopped());
      return;
    }
    final now = _now;
    final left = t.leftAt(now, habit.target);
    _goal = Timer(left, _complete);
    if (left > Duration.zero) {
      _alert((a) => a.timerStarted(habit: habit.name, minutes: habit.target, endsAt: now.add(left)));
    }
  }

  /// One at a time, so a pause right after a start can't be overtaken by it.
  void _alert(Future<void> Function(TimerAlerts alerts) action) {
    final service = ref.read(timerAlertsProvider);
    if (service == null) return;
    _alerts = _alerts.then((_) => action(service)).catchError((Object _) {});
  }
}

final habitTimerProvider = NotifierProvider<HabitTimerController, HabitTimer?>(HabitTimerController.new);
