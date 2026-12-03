import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/format.dart';
import '../data/habit.dart';
import '../data/habit_repository.dart';
import '../data/habits_sample_data.dart';

/// Max active habits per user (spec §5.2).
const maxActiveHabits = 15;

/// Load state of the habits (always loaded with sample data).
class HabitsLoadController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  void set(AsyncValue<void> v) => state = v;
}

final habitsLoadProvider = NotifierProvider<HabitsLoadController, AsyncValue<void>>(HabitsLoadController.new);

class HabitsController extends Notifier<List<Habit>> {
  @override
  List<Habit> build() {
    if (ref.watch(habitRepositoryProvider) is DemoHabitRepository) return HabitsSampleData.habits;
    Future.microtask(refresh);
    return const [];
  }

  /// Reloads today's habits and log values from the repository.
  Future<void> refresh() async {
    final load = ref.read(habitsLoadProvider.notifier)..set(const AsyncLoading());
    try {
      final snap = await ref.read(habitRepositoryProvider).fetchToday(Fmt.isoDate(ref.read(clockProvider)()));
      if (snap == null || !ref.mounted) return;
      state = snap.habits;
      ref.read(todayLogsProvider.notifier).replace(snap.values);
      load.set(const AsyncData(null));
    } catch (e, st) {
      load.set(AsyncError(e, st));
    }
  }

  List<Habit> get active => state.where((h) => !h.archived).toList();

  Habit? byId(String id) {
    for (final h in state) {
      if (h.id == id) return h;
    }
    return null;
  }

  /// Returns an error message, or null on success.
  Future<String?> create(Habit draft) async {
    if (active.length >= maxActiveHabits) {
      return 'You can have up to $maxActiveHabits active habits. Archive one first.';
    }
    try {
      final created = await ref.read(habitRepositoryProvider).create(draft);
      state = [...state, created];
      return null;
    } catch (e) {
      return 'Could not create the habit. Try again.';
    }
  }

  Future<String?> update(Habit habit) async {
    final before = state;
    state = [for (final h in state) h.id == habit.id ? habit : h];
    try {
      await ref.read(habitRepositoryProvider).update(habit);
      return null;
    } catch (_) {
      state = before;
      return 'Could not save changes.';
    }
  }

  Future<String?> setArchived(String id, {required bool archived}) async {
    final before = state;
    state = [for (final h in state) h.id == id ? h.copyWith(archived: archived) : h];
    try {
      await ref.read(habitRepositoryProvider).archive(id, archived: archived);
      return null;
    } catch (_) {
      state = before;
      return 'Could not archive the habit.';
    }
  }

  Future<String?> delete(String id) async {
    final before = state;
    state = state.where((h) => h.id != id).toList();
    try {
      await ref.read(habitRepositoryProvider).delete(id);
      return null;
    } catch (_) {
      state = before;
      return 'Could not delete the habit.';
    }
  }
}

final habitsProvider = NotifierProvider<HabitsController, List<Habit>>(HabitsController.new);

final activeHabitsProvider = Provider<List<Habit>>(
  (ref) => ref.watch(habitsProvider).where((h) => !h.archived).toList(),
);

/// Today's log values (habitId → value) with optimistic writes.
class TodayLogsController extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() =>
      ref.watch(habitRepositoryProvider) is DemoHabitRepository ? Map.of(HabitsSampleData.todayValues) : {};

  void replace(Map<String, int> values) => state = values;

  String get _today => Fmt.isoDate(ref.read(clockProvider)());

  int valueOf(String habitId) => state[habitId] ?? 0;

  /// Toggles a check habit. Returns an error message if the write was rolled back.
  Future<String?> toggle(Habit habit) {
    final next = valueOf(habit.id) >= habit.target ? 0 : habit.target;
    return _write(habit, next);
  }

  /// Adds one to a count habit; wraps to 0 after the target (like the design).
  Future<String?> increment(Habit habit) {
    final v = valueOf(habit.id);
    return _write(habit, v >= habit.target ? 0 : v + 1);
  }

  Future<String?> _write(Habit habit, int value) async {
    final before = state;
    state = {...state, habit.id: value};
    try {
      final repo = ref.read(habitRepositoryProvider);
      if (value == 0) {
        await repo.deleteLog(habit.id, _today);
      } else {
        await repo.upsertLog(habit.id, _today, value);
      }
      return null;
    } catch (_) {
      if (ref.mounted) state = before;
      return "Couldn't save “${habit.name}”. Check your connection.";
    }
  }
}

final todayLogsProvider =
    NotifierProvider<TodayLogsController, Map<String, int>>(TodayLogsController.new);

/// Derived progress for today.
class TodayProgress {
  const TodayProgress(this.done, this.total);
  final int done;
  final int total;
  double get ratio => total == 0 ? 0 : done / total;
  int get left => total - done;
  bool get perfect => total > 0 && done == total;
}

final todayProgressProvider = Provider<TodayProgress>((ref) {
  final now = ref.watch(clockProvider)();
  final habits = ref.watch(activeHabitsProvider).where((h) => h.schedule.isScheduledOn(now));
  final logs = ref.watch(todayLogsProvider);
  final done = habits.where((h) => (logs[h.id] ?? 0) >= h.target).length;
  return TodayProgress(done, habits.length);
});
