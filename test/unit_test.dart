import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tubespab/core/theme/app_theme.dart';
import 'package:tubespab/core/utils/format.dart';
import 'package:tubespab/core/widgets/sleep_stepper.dart';
import 'package:tubespab/features/habits/data/habit.dart';
import 'package:tubespab/features/habits/data/habit_repository.dart';
import 'package:tubespab/features/habits/data/habits_sample_data.dart';
import 'package:tubespab/features/habits/providers/habits_providers.dart';

class _FailingRepo extends DemoHabitRepository {
  @override
  Future<void> upsertLog(String habitId, String date, int value) async => throw Exception('offline');

  @override
  Future<void> deleteLog(String habitId, String date) async => throw Exception('offline');
}

void main() {
  group('Fmt', () {
    test('ISO week of 26 Oct 2026 is 44', () {
      expect(Fmt.isoWeek(DateTime(2026, 10, 26)), 44);
    });

    test('sleep label', () {
      expect(SleepStepper.format(5.5), '5.5 h');
      expect(SleepStepper.format(7), '7 h');
    });
  });

  group('Habit', () {
    test('streak adds today only when done', () {
      const h = Habit(id: 'x', name: 'x', icon: 'book', color: 'lavender', streakBeforeToday: 11);
      expect(h.streakWith(doneToday: true), 12);
      expect(h.streakWith(doneToday: false), 11);
    });

    test('weekday schedules', () {
      const h = HabitSchedule.weekdays([1, 3, 5]);
      expect(h.isScheduledOn(DateTime(2026, 10, 26)), isTrue); // Monday
      expect(h.isScheduledOn(DateTime(2026, 10, 27)), isFalse); // Tuesday
      expect(h.label, 'Mon, Wed, Fri');
    });

    test('palette keys accept names and spec hexes', () {
      expect(HabitPalette.forKey('#7FB3F5'), HabitPalette.sky);
      expect(HabitPalette.forKey('mint'), HabitPalette.mint);
      expect(HabitPalette.forKey('unknown'), HabitPalette.lavender);
    });

    test('heatmap sample is deterministic', () {
      expect(HabitsSampleData.pastHeatLevels(), HabitsSampleData.pastHeatLevels());
      expect(HabitsSampleData.pastHeatLevels().length, 77);
    });
  });

  group('TodayLogsController', () {
    ProviderContainer make({HabitRepository? repo}) {
      final c = ProviderContainer(overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 10, 26, 20)),
        if (repo != null) habitRepositoryProvider.overrideWithValue(repo),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test('sample state is 2 of 5 done', () {
      final c = make();
      final p = c.read(todayProgressProvider);
      expect((p.done, p.total), (2, 5));
    });

    test('toggle and increment update progress', () async {
      final c = make();
      final habits = c.read(habitsProvider);
      final walk = habits.firstWhere((h) => h.id == 'h_walk');
      final water = habits.firstWhere((h) => h.id == 'h_water');
      await c.read(todayLogsProvider.notifier).toggle(walk);
      expect(c.read(todayProgressProvider).done, 3);
      for (var i = 0; i < 3; i++) {
        await c.read(todayLogsProvider.notifier).increment(water);
      }
      expect(c.read(todayLogsProvider)['h_water'], 8);
      expect(c.read(todayProgressProvider).done, 4);
      // A 9th tap wraps back to 0, like the design.
      await c.read(todayLogsProvider.notifier).increment(water);
      expect(c.read(todayLogsProvider)['h_water'], 0);
    });

    test('failed write rolls back and reports', () async {
      final c = make(repo: _FailingRepo());
      final walk = c.read(habitsProvider).firstWhere((h) => h.id == 'h_walk');
      final error = await c.read(todayLogsProvider.notifier).toggle(walk);
      expect(error, isNotNull);
      expect(c.read(todayLogsProvider)['h_walk'], 0);
      expect(c.read(todayProgressProvider).done, 2);
    });

    test('max 15 active habits', () async {
      final c = make();
      final ctrl = c.read(habitsProvider.notifier);
      for (var i = 0; i < 10; i++) {
        expect(await ctrl.create(Habit(id: '', name: 'H$i', icon: 'book', color: 'sky')), isNull);
      }
      expect(c.read(activeHabitsProvider).length, 15);
      expect(await ctrl.create(const Habit(id: '', name: 'One more', icon: 'book', color: 'sky')), isNotNull);
    });
  });
}
