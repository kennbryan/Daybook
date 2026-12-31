import '../../../core/utils/dates.dart';
import '../../../core/utils/format.dart';
import '../../check_in/data/journal.dart';
import '../../habits/data/habit_history.dart';
import 'insight.dart';

/// Check-ins needed before patterns are shown.
const minCheckIns = 7;

/// Days needed on both sides of a comparison.
const _minDays = 3;

/// Smallest mood difference worth pointing out.
const notableMoodDiff = 0.3;

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// Builds the weekly insight from the user's own logs and check-ins.
WeeklyInsight buildInsight({
  required HabitHistory history,
  required Map<String, Journal> journals,
  required DateTime now,
}) {
  final today = history.today;
  final days = [for (var i = 0; i < 30; i++) addDays(today, -i)];
  final checkIns = [for (final d in days) ?journals[dayKey(d)]];
  final enough = checkIns.length >= minCheckIns;
  final moods = enough ? _moodByHabit(history, journals, days) : const <MoodByHabit>[];

  return WeeklyInsight(
    weekId: '${addDays(today, 4 - today.weekday).year}-W${Fmt.isoWeek(today)}',
    headline: _headline(checkIns, moods),
    checkInDays: checkIns.length,
    updatedLabel: 'updated ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
    moodByHabit: moods.take(4).toList(),
    cards: [
      if (enough) _sleepCard(checkIns),
      ..._habitCards(history),
    ],
    tip: _tip(history),
    source: enough ? 'template' : 'insufficient_data',
  );
}

double _mean(Iterable<num> values) => values.fold<double>(0, (a, b) => a + b) / values.length;

List<MoodByHabit> _moodByHabit(HabitHistory history, Map<String, Journal> journals, List<DateTime> days) {
  final rows = <MoodByHabit>[];
  for (final r in history.records) {
    if (r.habit.archived) continue;
    final done = <int>[], missed = <int>[];
    for (final day in days) {
      final journal = journals[dayKey(day)];
      if (journal == null || !r.dueOn(day)) continue;
      (history.isDone(r, day) ? done : missed).add(journal.mood);
    }
    if (done.length < _minDays || missed.length < _minDays) continue;
    rows.add(MoodByHabit(label: r.habit.name, done: _mean(done), missed: _mean(missed), habitId: r.habit.id));
  }
  return rows..sort((a, b) => b.diff.compareTo(a.diff));
}

String _headline(List<Journal> checkIns, List<MoodByHabit> moods) {
  if (checkIns.isEmpty) return 'Check in each day to see what shapes your mood.';
  final left = minCheckIns - checkIns.length;
  if (left > 0) return '$left more ${left == 1 ? 'check-in' : 'check-ins'} until your first insight.';
  if (moods.isNotEmpty && moods.first.diff >= notableMoodDiff) {
    return 'Your mood is higher on days you do “${moods.first.label}”.';
  }
  return 'Your mood averages ${_mean(checkIns.map((j) => j.mood)).toStringAsFixed(1)} out of 5. '
      'No habit stands out yet.';
}

InsightCard _sleepCard(List<Journal> checkIns) {
  final good = checkIns.where((j) => j.mood >= 4).map((j) => j.sleepHours);
  final other = checkIns.where((j) => j.mood < 4).map((j) => j.sleepHours);
  if (good.length >= _minDays && other.length >= _minDays) {
    final minutes = ((_mean(good) - _mean(other)) * 60).round();
    if (minutes.abs() >= 15) {
      return InsightCard(
        type: 'sleep',
        metric: '${minutes > 0 ? '+' : '−'}${minutes.abs()} min',
        title: 'Sleep on good days',
        body: 'You sleep ${minutes > 0 ? 'longer' : 'less'} on days with a good mood than on other days.',
      );
    }
  }
  return InsightCard(
    type: 'sleep',
    metric: '${_mean(checkIns.map((j) => j.sleepHours)).toStringAsFixed(1)} h',
    title: 'Average sleep',
    body: 'Across your last ${checkIns.length} check-ins.',
  );
}

/// The most and least consistent habits, once they have a week behind them.
List<InsightCard> _habitCards(HabitHistory history) {
  final ranked = [
    for (final r in history.records)
      if (!r.habit.archived && daysBetween(r.createdOn, history.today) >= 7) (r, history.withStats(r).rate30),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  if (ranked.isEmpty) return const [];

  InsightCard card((HabitRecord, double) e, String type, String title) {
    final n = history.doneInWindow(e.$1);
    return InsightCard(
      type: type,
      metric: '${(e.$2 * 100).round()}%',
      title: title,
      body: '“${e.$1.habit.name}”: done on $n ${n == 1 ? 'day' : 'days'} in the last 30.',
      habit: e.$1.habit.id,
    );
  }

  return [
    card(ranked.first, 'keystone', 'Most consistent'),
    if (ranked.length > 1 && ranked.last.$2 < ranked.first.$2) card(ranked.last, 'struggle', 'Needs attention'),
  ];
}

/// Points out the weakest weekday when it is clearly below the rest.
String _tip(HabitHistory history) {
  final byWeekday = List.generate(7, (_) => <double>[]);
  for (var i = 1; i <= 84; i++) {
    final day = addDays(history.today, -i);
    final ratio = history.ratioOn(day);
    if (ratio != null) byWeekday[day.weekday - 1].add(ratio);
  }
  if (byWeekday.any((d) => d.length < 2)) return '';
  final means = byWeekday.map(_mean).toList();
  var worst = 0;
  for (var i = 1; i < 7; i++) {
    if (means[i] < means[worst]) worst = i;
  }
  if (_mean(means) - means[worst] < 0.1) return '';
  return '${_weekdays[worst]} is your toughest day. Start it with your easiest habit.';
}
