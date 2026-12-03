import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'habit.dart';

/// Today's scheduled habits and their log values.
class TodaySnapshot {
  const TodaySnapshot(this.habits, this.values);
  final List<Habit> habits;
  final Map<String, int> values;
}

/// Where habits and their daily logs are stored.
abstract interface class HabitRepository {
  /// Null when the sample data is used instead.
  Future<TodaySnapshot?> fetchToday(String date);
  Future<void> upsertLog(String habitId, String date, int value);
  Future<void> deleteLog(String habitId, String date);
  Future<Habit> create(Habit habit);
  Future<void> update(Habit habit);
  Future<void> archive(String habitId, {required bool archived});
  Future<void> delete(String habitId);
}

/// Local, in-memory implementation (sample data).
class DemoHabitRepository implements HabitRepository {
  var _seq = 0;

  @override
  Future<TodaySnapshot?> fetchToday(String date) async => null;

  @override
  Future<void> upsertLog(String habitId, String date, int value) async {}

  @override
  Future<void> deleteLog(String habitId, String date) async {}

  @override
  Future<Habit> create(Habit habit) async => Habit(
        id: 'h_local_${++_seq}',
        name: habit.name,
        icon: habit.icon,
        color: habit.color,
        type: habit.type,
        target: habit.target,
        unit: habit.unit,
        schedule: habit.schedule,
      );

  @override
  Future<void> update(Habit habit) async {}

  @override
  Future<void> archive(String habitId, {required bool archived}) async {}

  @override
  Future<void> delete(String habitId) async {}
}

final habitRepositoryProvider = Provider<HabitRepository>((ref) => DemoHabitRepository());
