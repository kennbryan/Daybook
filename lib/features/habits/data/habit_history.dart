import 'dart:math' as math;

import '../../../core/utils/dates.dart';
import '../../../core/widgets/heatmap.dart';
import 'habit.dart';

/// A stored habit with the dates that decide which days count for it.
class HabitRecord {
  const HabitRecord({required this.habit, required this.createdOn, this.archivedOn});

  final Habit habit;
  final DateTime createdOn;
  final DateTime? archivedOn;

  /// Whether the habit was expected on [day].
  bool dueOn(DateTime day) =>
      !day.isBefore(createdOn) &&
      (archivedOn == null || day.isBefore(archivedOn!)) &&
      habit.schedule.isScheduledOn(day);

  Map<String, dynamic> toJson() => {
        'id': habit.id,
        ...habit.toJson(),
        'createdOn': dayKey(createdOn),
        if (archivedOn != null) 'archivedOn': dayKey(archivedOn!),
      };

  static HabitRecord fromJson(Map<String, dynamic> j) {
    final archivedOn = j['archivedOn'] as String?;
    return HabitRecord(
      habit: Habit.fromJson(j).copyWith(archived: archivedOn != null),
      createdOn: DateTime.parse(j['createdOn'] as String),
      archivedOn: archivedOn == null ? null : DateTime.parse(archivedOn),
    );
  }
}

/// One day's value, with the target that applied that day.
class LogEntry {
  const LogEntry(this.value, this.target);

  final int value;
  final int target;

  bool get done => value >= target;
  double get ratio => target <= 0 ? 1 : (value / target).clamp(0, 1).toDouble();

  List<int> toJson() => [value, target];
  static LogEntry fromJson(List<dynamic> j) => LogEntry(j[0] as int, j[1] as int);
}

/// Day key → habit id → entry.
typedef HabitLogs = Map<String, Map<String, LogEntry>>;

/// Numbers shown across all habits.
class HabitsOverview {
  const HabitsOverview({
    required this.rate30,
    required this.perfectDays,
    required this.bestStreak,
    required this.pastWeekRatios,
    required this.pastLevels,
  });

  /// 0..1 over the last 30 days.
  final double rate30;
  final int perfectDays;
  final int bestStreak;

  /// Completion of the 6 days before today, oldest first.
  final List<double> pastWeekRatios;

  /// Heatmap levels from the Monday 11 weeks ago through yesterday.
  final List<int> pastLevels;
}

/// Streaks, rates and heatmaps computed from the stored logs. Each number is
/// computed once per instance, so the inputs must not change afterwards.
///
/// Days are counted as whole numbers inside, which keeps years of history fast.
class HabitHistory {
  HabitHistory({required this.records, required this.logs, required this.today});

  final List<HabitRecord> records;
  final HabitLogs logs;
  final DateTime today;

  static const _window = 30;

  late final int _today = _dayNumber(today);
  late final Map<int, Map<String, LogEntry>> _logs = {
    for (final e in logs.entries) _dayNumber(DateTime.parse(e.key)): e.value,
  };
  late final Map<String, _Track> _tracks = {
    for (final r in records) r.habit.id: _Track(r, _logs, _today),
  };

  static int _dayNumber(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

  LogEntry? entry(HabitRecord r, DateTime day) => _logs[_dayNumber(day)]?[r.habit.id];
  bool isDone(HabitRecord r, DateTime day) => entry(r, day)?.done ?? false;

  /// The habit with its streak, rate and recent days filled in.
  Habit withStats(HabitRecord r) {
    final t = _tracks[r.habit.id]!;
    final (done, due) = t.completion;
    return r.habit.withStats(
      streakBeforeToday: t.streaks.$1,
      bestStreak: t.streaks.$2,
      rate30: due == 0 ? 0 : done / due,
      history: [
        for (var day = _today - 6; day < _today; day++) t.dueOn(day) ? t.doneOn(day) : null,
      ],
    );
  }

  int doneInWindow(HabitRecord r) {
    final t = _tracks[r.habit.id]!;
    return [for (var i = 0; i < _window; i++) _today - i].where((d) => t.dueOn(d) && t.doneOn(d)).length;
  }

  /// Share of the habits due on [day] that were done, or null when none were due.
  double? ratioOn(DateTime day) => _ratioOn(_dayNumber(day));

  double? _ratioOn(int day) {
    var due = 0, done = 0;
    for (final t in _tracks.values) {
      if (!t.dueOn(day)) continue;
      due++;
      if (t.doneOn(day)) done++;
    }
    return due == 0 ? null : done / due;
  }

  late final HabitsOverview overview = _overview();

  HabitsOverview _overview() {
    var done = 0.0, due = 0.0, best = 0, perfect = 0;
    var first = _today + 1;
    for (final t in _tracks.values) {
      final (d, e) = t.completion;
      done += d;
      due += e;
      final (current, b) = t.streaks;
      best = math.max(best, math.max(b, current + (t.dueOn(_today) && t.doneOn(_today) ? 1 : 0)));
      first = math.min(first, t.created);
    }
    for (var day = first; day <= _today; day++) {
      if (_ratioOn(day) == 1) perfect++;
    }
    return HabitsOverview(
      rate30: due == 0 ? 0 : done / due,
      perfectDays: perfect,
      bestStreak: best,
      pastWeekRatios: [for (var day = _today - 6; day < _today; day++) _ratioOn(day) ?? 0],
      pastLevels: [for (var day = _heatmapStart; day < _today; day++) HeatCell.levelFor(_ratioOn(day) ?? 0)],
    );
  }

  /// Heatmap levels of one habit, same days as [HabitsOverview.pastLevels].
  List<int> levelsFor(String habitId) {
    final t = _tracks[habitId];
    return [
      for (var day = _heatmapStart; day < _today; day++)
        HeatCell.levelFor(t != null && t.dueOn(day) ? t.entry(day)?.ratio ?? 0 : 0),
    ];
  }

  int get _heatmapStart => _today - (77 + today.weekday - 1);
}

/// One habit's days, see [HabitHistory].
class _Track {
  _Track(this.record, this._logs, this._today)
      : created = HabitHistory._dayNumber(record.createdOn),
        _archived = record.archivedOn == null ? null : HabitHistory._dayNumber(record.archivedOn!);

  final HabitRecord record;
  final Map<int, Map<String, LogEntry>> _logs;
  final int _today;
  final int created;
  final int? _archived;

  late final _id = record.habit.id;
  late final _schedule = record.habit.schedule;

  /// 1 = Monday … 7 = Sunday. Day 0 (1 January 1970) was a Thursday.
  static int _weekday(int day) => (day + 3) % 7 + 1;

  bool dueOn(int day) =>
      day >= created &&
      (_archived == null || day < _archived) &&
      (_schedule.kind != ScheduleKind.weekdays || _schedule.days.contains(_weekday(day)));

  LogEntry? entry(int day) => _logs[day]?[_id];
  bool doneOn(int day) => entry(day)?.done ?? false;

  /// (streak through yesterday, best streak through yesterday).
  late final (int, int) streaks = _streaks();

  /// Days off never break a streak. "N× a week" habits break only when a full
  /// week ends below N.
  (int, int) _streaks() {
    final quota = _schedule.timesPerWeek;
    final end = math.min(_today, _archived ?? _today);
    var run = 0, best = 0, weekDone = 0;
    for (var day = created; day < end; day++) {
      if (dueOn(day)) {
        if (doneOn(day)) {
          run++;
          weekDone++;
          best = math.max(best, run);
        } else if (quota == null) {
          run = 0;
        }
      }
      if (quota != null && _weekday(day) == DateTime.sunday) {
        if (day - 6 >= created && weekDone < quota) run = 0;
        weekDone = 0;
      }
    }
    return (run, best);
  }

  /// (done, expected) over the last 30 days. Today counts only once it is done.
  late final (double, double) completion = _completion();

  (double, double) _completion() {
    var done = 0, due = 0;
    for (var day = _today - HabitHistory._window + 1; day <= _today; day++) {
      if (!dueOn(day)) continue;
      final d = doneOn(day);
      if (d) done++;
      if (d || day < _today) due++;
    }
    final quota = _schedule.timesPerWeek;
    final expected = quota == null ? due.toDouble() : due * quota / 7;
    return (math.min(done.toDouble(), expected), expected);
  }
}
