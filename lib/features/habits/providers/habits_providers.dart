import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/format.dart';
import '../data/habit.dart';
import '../data/habit_history.dart';
import '../data/habit_repository.dart';

/// Max active habits per user (spec §5.2).
const maxActiveHabits = 15;

class HabitsController extends Notifier<List<Habit>> {
  Map<String, String> lastFieldErrors = const {};
  var _didInitialRefresh = false;

  @override
  List<Habit> build() {
    lastFieldErrors = const {};
    _didInitialRefresh = false;
    final repo = ref.watch(habitRepositoryProvider);
    final today = ref.watch(todayProvider);
    if (repo is OfflineHabitRepository) return repo.habits(today);
    Future.microtask(() {
      if (!_didInitialRefresh && ref.mounted) refresh();
    });
    // Shown until the server answers, and when there is no connection.
    return repo is RemoteHabitRepository ? repo.lastKnown.habits(today) : const [];
  }

  /// Reloads today's habits and log values from the repository.
  Future<void> refresh() async {
    _didInitialRefresh = true;
    final load = ref.read(habitsLoadProvider.notifier)..set(const AsyncLoading());
    try {
      final snap = await ref.read(habitRepositoryProvider).fetchToday(dayKey(ref.read(todayProvider)));
      if (!ref.mounted) return;
      if (snap != null) {
        state = snap.habits;
        ref.read(todayLogsProvider.notifier).replace(snap.values);
      }
      load.set(const AsyncData(null));
    } catch (e, st) {
      if (ref.mounted) load.set(AsyncError(e, st));
    }
  }

  /// Re-reads streaks, rates and history after a log or habit was saved.
  void reload() {
    if (!ref.mounted) return;
    final repo = ref.read(habitRepositoryProvider);
    state = repo is OfflineHabitRepository ? repo.habits(ref.read(todayProvider)) : [...state];
  }

  void upsertLocal(Habit habit) {
    state = state.any((h) => h.id == habit.id)
        ? [for (final h in state) h.id == habit.id ? habit : h]
        : [...state, habit];
  }

  void _afterSave({Habit? upsert, String? removeId}) {
    if (ref.read(habitRepositoryProvider) is OfflineHabitRepository) return reload();
    if (!ref.exists(habitListProvider)) return;
    final list = ref.read(habitListProvider.notifier);
    if (upsert != null) list.reconcileHabit(upsert);
    if (removeId != null) list.removeHabit(removeId);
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
    lastFieldErrors = const {};
    if (active.length >= maxActiveHabits) {
      return 'You can have up to $maxActiveHabits active habits. Archive one first.';
    }
    final Habit created;
    try {
      created = await ref.read(habitRepositoryProvider).create(draft);
    } on ApiException catch (e) {
      lastFieldErrors = e.fieldErrors;
      return e.message;
    } catch (_) {
      return 'Could not create the habit. Try again.';
    }
    if (!ref.mounted) return null;
    state = [...state, created];
    _afterSave(upsert: created);
    return null;
  }

  Future<String?> update(Habit habit) async {
    lastFieldErrors = const {};
    final before = state;
    upsertLocal(habit);
    final Habit saved;
    try {
      saved = await ref.read(habitRepositoryProvider).update(habit);
    } on ApiException catch (e) {
      if (ref.mounted) state = before;
      lastFieldErrors = e.fieldErrors;
      return e.message;
    } catch (_) {
      if (ref.mounted) state = before;
      return 'Could not save changes.';
    }
    if (!ref.mounted) return null;
    upsertLocal(saved);
    _afterSave(upsert: saved);
    return null;
  }

  Future<String?> setArchived(String id, {required bool archived}) async {
    if (!archived && active.length >= maxActiveHabits) {
      return 'You can have up to $maxActiveHabits active habits. Archive another one first.';
    }
    final before = state;
    state = [for (final h in state) h.id == id ? h.copyWith(archived: archived) : h];
    final Habit saved;
    try {
      saved = await ref.read(habitRepositoryProvider).archive(id, archived: archived);
    } on ApiException catch (e) {
      if (ref.mounted) state = before;
      return e.message;
    } catch (_) {
      if (ref.mounted) state = before;
      return archived ? 'Could not archive the habit.' : 'Could not restore the habit.';
    }
    if (!ref.mounted) return null;
    upsertLocal(saved);
    _afterSave(upsert: saved);
    return null;
  }

  Future<String?> delete(String id) async {
    final before = state;
    state = state.where((h) => h.id != id).toList();
    try {
      await ref.read(habitRepositoryProvider).delete(id);
    } on ApiException catch (e) {
      if (ref.mounted) state = before;
      return e.message;
    } catch (_) {
      if (ref.mounted) state = before;
      return 'Could not delete the habit.';
    }
    if (!ref.mounted) return null;
    _afterSave(removeId: id);
    return null;
  }
}

final habitsProvider = NotifierProvider<HabitsController, List<Habit>>(HabitsController.new);

/// State of the last load from the server.
class HabitsLoadController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  void set(AsyncValue<void> next) => state = next;
}

final habitsLoadProvider =
    NotifierProvider<HabitsLoadController, AsyncValue<void>>(HabitsLoadController.new);

final activeHabitsProvider = Provider<List<Habit>>(
  (ref) => ref.watch(habitsProvider).where((h) => !h.archived).toList(),
);

/// Totals across all habits; follows every habit and log change.
final habitsOverviewProvider = Provider<HabitsOverview>((ref) {
  final habits = ref.watch(habitsProvider);
  return ref.watch(habitRepositoryProvider).overview(habits, ref.watch(todayProvider));
});

/// Today's log values (habitId → value) with optimistic writes.
class TodayLogsController extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() {
    final repo = ref.watch(habitRepositoryProvider);
    final today = ref.watch(todayProvider);
    // With an account, newer values arrive through [HabitsController.refresh].
    return switch (repo) {
      OfflineHabitRepository() => repo.valuesOn(today),
      RemoteHabitRepository() => repo.lastKnown.valuesOn(today),
      _ => const {},
    };
  }

  void replace(Map<String, int> values) => state = values;

  Future<void> _tail = Future.value();

  /// The day on screen, so a tap right at midnight counts for the day shown.
  String get _today => dayKey(ref.read(todayProvider));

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

  /// Sets the minutes of a habit, for [day] when it is not the day on screen.
  Future<String?> setValue(Habit habit, int value, {String? day}) => _write(habit, value, on: day);

  Future<String?> _write(Habit habit, int value, {String? on}) async {
    final before = valueOf(habit.id);
    final day = on ?? _today;
    final shown = day == _today;
    if (shown) state = {...state, habit.id: value};
    final repo = ref.read(habitRepositoryProvider);
    // One write at a time, so quick taps reach the server in order.
    final run = _tail.then((_) => value == 0 ? repo.deleteLog(habit.id, day) : repo.upsertLog(habit.id, day, value));
    _tail = run.then((_) {}, onError: (_) {});
    try {
      await run;
      if (ref.mounted) ref.read(habitsProvider.notifier).reload();
      return null;
    } catch (e) {
      // Undo this tap only; a later tap may already have changed the value.
      if (ref.mounted && shown && state[habit.id] == value) state = {...state, habit.id: before};
      return e is ApiException ? e.message : "Couldn't save “${habit.name}”. Try again.";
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
  final now = ref.watch(todayProvider);
  final habits = ref.watch(activeHabitsProvider).where((h) => h.schedule.isScheduledOn(now));
  final logs = ref.watch(todayLogsProvider);
  final done = habits.where((h) => (logs[h.id] ?? 0) >= h.target).length;
  return TodayProgress(done, habits.length);
});

class HabitFilter {
  const HabitFilter({this.query = '', this.type, this.archivedOnly = false});

  final String query;
  final HabitType? type;
  final bool archivedOnly;

  bool get isDefault => query.isEmpty && type == null && !archivedOnly;

  bool matches(Habit h) =>
      h.archived == archivedOnly &&
      (type == null || h.type == type) &&
      (query.isEmpty || h.name.toLowerCase().contains(query.toLowerCase()));

  @override
  bool operator ==(Object other) =>
      other is HabitFilter && other.query == query && other.type == type && other.archivedOnly == archivedOnly;

  @override
  int get hashCode => Object.hash(query, type, archivedOnly);
}

class HabitListState {
  const HabitListState({
    this.habits = const [],
    this.filter = const HabitFilter(),
    this.loading = false,
    this.error,
  });

  final List<Habit> habits;
  final HabitFilter filter;
  final bool loading;
  final String? error;
}

class _OfflineFilterController extends Notifier<HabitFilter> {
  @override
  HabitFilter build() {
    ref.watch(habitRepositoryProvider);
    return const HabitFilter();
  }

  void set(HabitFilter f) => state = f;
}

final _offlineFilterProvider = NotifierProvider<_OfflineFilterController, HabitFilter>(_OfflineFilterController.new);

class HabitListController extends Notifier<HabitListState> {
  var _seq = 0;
  var _didInitialLoad = false;

  bool get _isOffline => ref.read(habitRepositoryProvider) is OfflineHabitRepository;

  @override
  HabitListState build() {
    _seq = 0;
    _didInitialLoad = false;
    if (ref.watch(habitRepositoryProvider) is OfflineHabitRepository) {
      final filter = ref.watch(_offlineFilterProvider);
      return HabitListState(habits: ref.watch(habitsProvider).where(filter.matches).toList(), filter: filter);
    }
    Future.microtask(() {
      if (!_didInitialLoad && ref.mounted) refresh();
    });
    return const HabitListState(loading: true);
  }

  Future<void> refresh() async {
    _didInitialLoad = true;
    final f = state.filter;
    if (_isOffline) return;
    final seq = ++_seq;
    state = HabitListState(habits: state.habits, filter: f, loading: true);
    try {
      final items = await ref.read(habitRepositoryProvider).fetchHabits(
            query: f.query,
            type: f.type,
            archived: f.archivedOnly,
          );
      if (!ref.mounted || seq != _seq) return;
      state = HabitListState(habits: items, filter: f);
    } on ApiException catch (e) {
      if (ref.mounted && seq == _seq) state = HabitListState(habits: state.habits, filter: f, error: e.message);
    } catch (_) {
      if (ref.mounted && seq == _seq) {
        state = HabitListState(habits: state.habits, filter: f, error: "Couldn't load habits. Try again.");
      }
    }
  }

  Future<void> _setFilter(HabitFilter next) async {
    if (next == state.filter) return;
    if (_isOffline) {
      ref.read(_offlineFilterProvider.notifier).set(next);
      return;
    }
    state = HabitListState(habits: state.habits, filter: next, loading: state.loading);
    await refresh();
  }

  Future<void> setQuery(String q) =>
      _setFilter(HabitFilter(query: q.trim(), type: state.filter.type, archivedOnly: state.filter.archivedOnly));

  Future<void> setType(HabitType? type) => _setFilter(HabitFilter(query: state.filter.query, type: type));

  Future<void> setArchivedOnly(bool archived) =>
      _setFilter(HabitFilter(query: state.filter.query, archivedOnly: archived));

  Future<void> clearFilters() => _setFilter(const HabitFilter());

  void reconcileHabit(Habit habit) {
    if (_isOffline) return;
    final list = state.habits.where((h) => h.id != habit.id).toList();
    if (state.filter.matches(habit)) {
      final i = state.habits.indexWhere((h) => h.id == habit.id);
      i >= 0 ? list.insert(i, habit) : list.add(habit);
    }
    state = HabitListState(habits: list, filter: state.filter, loading: state.loading, error: state.error);
  }

  void removeHabit(String id) {
    if (_isOffline) return;
    state = HabitListState(
      habits: state.habits.where((h) => h.id != id).toList(),
      filter: state.filter,
      loading: state.loading,
      error: state.error,
    );
  }
}

final habitListProvider = NotifierProvider<HabitListController, HabitListState>(HabitListController.new);

final habitDetailProvider = FutureProvider.autoDispose.family<Habit, String>(
  (ref, habitId) async {
    final repo = ref.watch(habitRepositoryProvider);
    if (repo is OfflineHabitRepository) {
      return ref.read(habitsProvider.notifier).byId(habitId) ?? await repo.fetchById(habitId);
    }
    final fresh = await repo.fetchById(habitId);
    if (ref.mounted) {
      ref.read(habitsProvider.notifier).upsertLocal(fresh);
      if (ref.exists(habitListProvider)) ref.read(habitListProvider.notifier).reconcileHabit(fresh);
    }
    return fresh;
  },
  retry: (retryCount, error) => null,
);
