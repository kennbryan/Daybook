import 'package:flutter_test/flutter_test.dart';
import 'package:tubespab/core/utils/dates.dart';
import 'package:tubespab/core/utils/format.dart';
import 'package:tubespab/core/widgets/heatmap.dart';
import 'package:tubespab/features/check_in/data/journal.dart';
import 'package:tubespab/features/habits/data/habit.dart';
import 'package:tubespab/features/habits/data/habit_history.dart';
import 'package:tubespab/features/insights/data/insight_builder.dart';

final monday = DateTime(2026, 10, 26);

HabitRecord record({
  String id = 'a',
  int startedDaysAgo = 10,
  HabitSchedule schedule = const HabitSchedule.daily(),
  int? archivedDaysAgo,
}) =>
    HabitRecord(
      habit: Habit(id: id, name: 'Habit $id', icon: 'book', color: 'sky', schedule: schedule),
      createdOn: addDays(monday, -startedDaysAgo),
      archivedOn: archivedDaysAgo == null ? null : addDays(monday, -archivedDaysAgo),
    );

/// Logs habit [id] as done on each of the given days before [monday].
HabitLogs doneOn(Iterable<int> daysAgo, {String id = 'a'}) => {
      for (final d in daysAgo) dayKey(addDays(monday, -d)): {id: const LogEntry(1, 1)},
    };

HabitHistory history(HabitRecord r, HabitLogs logs) => HabitHistory(records: [r], logs: logs, today: monday);

void main() {
  group('streaks', () {
    test('count back from yesterday and stop at a missed day', () {
      final r = record();
      final h = history(r, doneOn([1, 2, 3, 5, 6, 7, 8])).withStats(r);
      expect((h.streakBeforeToday, h.bestStreak), (3, 4));
      expect(h.history, [true, true, false, true, true, true]);
    });

    test('are zero after missing yesterday', () {
      final r = record();
      expect(history(r, doneOn([2, 3, 4])).withStats(r).streakBeforeToday, 0);
    });

    test('ignore days off', () {
      // Mon/Wed/Fri: the last three due days before Monday are 3, 5 and 7 days ago.
      final r = record(schedule: const HabitSchedule.weekdays([1, 3, 5]));
      final h = history(r, doneOn([3, 5, 7])).withStats(r);
      expect(h.streakBeforeToday, 3);
      expect(h.history, [null, true, null, true, null, null]);
    });

    test('for "3× a week" survive rest days but not a week below 3', () {
      final r = record(startedDaysAgo: 21, schedule: const HabitSchedule.timesPerWeek(3));
      expect(history(r, doneOn([1, 3, 5, 8, 10, 12, 15, 17, 19])).withStats(r).streakBeforeToday, 9);
      expect(history(r, doneOn([1, 3, 5, 8, 10, 15, 17, 19])).withStats(r).streakBeforeToday, 3);
    });
  });

  group('completion', () {
    test('today counts only once it is done', () {
      final r = record(startedDaysAgo: 1);
      expect(history(r, doneOn([1])).withStats(r).rate30, 1);
      expect(history(r, doneOn([0])).withStats(r).rate30, 0.5);
    });

    test('a new habit starts at 0% and reaches 100% on its first day', () {
      final r = record(startedDaysAgo: 0);
      expect(history(r, {}).withStats(r).rate30, 0);
      expect(history(r, doneOn([0])).withStats(r).rate30, 1);
    });

    test('overview counts perfect days and ignores days after archiving', () {
      final h = HabitHistory(
        records: [record(startedDaysAgo: 3), record(id: 'b', startedDaysAgo: 3, archivedDaysAgo: 2)],
        logs: doneOn([0, 1, 2, 3]),
        today: monday,
      );
      // 3 days ago habit b was still active and missed.
      expect(h.ratioOn(addDays(monday, -3)), 0.5);
      expect(h.overview.perfectDays, 3);
      expect(h.overview.bestStreak, 4);
    });

    test('an old log keeps the target it was made with', () {
      final r = record();
      final logs = {dayKey(addDays(monday, -1)): {'a': const LogEntry(8, 8)}};
      expect(history(r, logs).isDone(r, addDays(monday, -1)), isTrue);
    });
  });

  test('heatmap always fills 12 full weeks', () {
    for (var i = 0; i < 7; i++) {
      final h = HabitHistory(records: const [], logs: const {}, today: addDays(monday, i));
      final cells = HeatCell.weeks(h.overview.pastLevels, 0);
      expect(cells.length, 84);
      expect(cells.indexWhere((c) => c.isToday), 77 + i);
    }
  });

  test('ISO weeks around New Year', () {
    expect(Fmt.isoWeek(DateTime(2026, 12, 31)), 53);
    expect(Fmt.isoWeek(DateTime(2027, 1, 3)), 53);
    expect(Fmt.isoWeek(DateTime(2027, 1, 4)), 1);
  });

  group('insight', () {
    Map<String, Journal> journals(int days, int Function(int daysAgo) mood) => {
          for (var i = 0; i < days; i++)
            dayKey(addDays(monday, -i)): Journal(
              date: dayKey(addDays(monday, -i)),
              mood: mood(i),
              energy: 3,
              sleepHours: mood(i) >= 4 ? 8 : 6,
            ),
        };

    test('says how many check-ins are missing instead of guessing', () {
      final i = buildInsight(history: history(record(), {}), journals: journals(5, (_) => 3), now: monday);
      expect(i.headline, '2 more check-ins until your first insight.');
      expect(i.moodByHabit, isEmpty);
    });

    test('finds the habit that goes with better days', () {
      final i = buildInsight(
        history: history(record(startedDaysAgo: 20), doneOn([0, 2, 4, 6, 8])),
        journals: journals(10, (d) => d.isEven ? 5 : 2),
        now: monday,
      );
      expect(i.headline, contains('Habit a'));
      expect(i.moodByHabit.single.diff, 3);
      expect(i.cards.first.metric, '+120 min');
      expect(i.checkInDays, 10);
    });

    test('works with no data at all', () {
      final i = buildInsight(
        history: HabitHistory(records: const [], logs: const {}, today: monday),
        journals: const {},
        now: monday,
      );
      expect(i.cards, isEmpty);
      expect((i.tip, i.weekNumber), ('', 44));
    });
  });
}
