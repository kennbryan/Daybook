import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/account_sync.dart';
import '../../../core/data/cloud_account.dart';
import '../../../core/data/daybook_store.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/format.dart';
import '../../auth/providers/auth_providers.dart';
import 'habit.dart';
import 'habit_history.dart';
import 'habits_sample_data.dart';

/// Today's scheduled habits and their log values.
class TodaySnapshot {
  const TodaySnapshot(this.habits, this.values);
  final List<Habit> habits;
  final Map<String, int> values;
}

/// Where habits and their daily logs are stored.
abstract interface class HabitRepository {
  /// Null when the habits are already on the device, see [OfflineHabitRepository].
  Future<TodaySnapshot?> fetchToday(String date);
  Future<List<Habit>> fetchHabits({String query = '', HabitType? type, bool archived = false});
  Future<Habit> fetchById(String habitId);
  Future<void> upsertLog(String habitId, String date, int value);
  Future<void> deleteLog(String habitId, String date);
  Future<Habit> create(Habit habit);
  Future<Habit> update(Habit habit);
  Future<Habit> archive(String habitId, {required bool archived});
  Future<void> delete(String habitId);

  /// Totals over [habits] as of [today].
  HabitsOverview overview(List<Habit> habits, DateTime today);

  /// Heatmap levels of one habit, same days as [HabitsOverview.pastLevels].
  List<int> pastLevels(Habit habit, DateTime today);
}

/// A repository that needs no server: everything can be read immediately.
abstract class OfflineHabitRepository implements HabitRepository {
  /// All habits (archived ones too) with streaks and rates as of [today].
  List<Habit> habits(DateTime today);

  /// Logged values on [day] (habitId → value).
  Map<String, int> valuesOn(DateTime day);

  /// The day new habits start on.
  DateTime get today;

  @override
  Future<TodaySnapshot?> fetchToday(String date) async => null;

  @override
  Future<List<Habit>> fetchHabits({String query = '', HabitType? type, bool archived = false}) async {
    final q = query.trim().toLowerCase();
    return habits(today)
        .where((h) => h.archived == archived && (type == null || h.type == type) && h.name.toLowerCase().contains(q))
        .toList();
  }

  @override
  Future<Habit> fetchById(String habitId) async =>
      habits(today).where((h) => h.id == habitId).firstOrNull ??
      (throw const ApiException('This habit no longer exists.', statusCode: 404));
}

/// Habits saved on the device.
class LocalHabitRepository extends OfflineHabitRepository {
  LocalHabitRepository(this._store, this._today);

  final DaybookStore _store;
  final DateTime Function() _today;

  HabitRecord _record(String id) => _store.habits.firstWhere((r) => r.habit.id == id);

  @override
  DateTime get today => _today();

  @override
  List<Habit> habits(DateTime today) {
    final history = _store.history(today);
    return [for (final r in history.records) history.withStats(r)];
  }

  @override
  Map<String, int> valuesOn(DateTime day) =>
      {for (final e in (_store.logs[dayKey(day)] ?? const <String, LogEntry>{}).entries) e.key: e.value.value};

  @override
  HabitsOverview overview(List<Habit> habits, DateTime today) => _store.history(today).overview;

  @override
  List<int> pastLevels(Habit habit, DateTime today) => _store.history(today).levelsFor(habit.id);

  @override
  Future<void> upsertLog(String habitId, String date, int value) =>
      _store.putLog(date, habitId, LogEntry(value, _record(habitId).habit.target));

  @override
  Future<void> deleteLog(String habitId, String date) => _store.putLog(date, habitId, null);

  @override
  Future<Habit> create(Habit habit) async {
    final created = habit.withId('h_${DateTime.now().microsecondsSinceEpoch}');
    await _store.addHabit(HabitRecord(habit: created, createdOn: dateOnly(today)));
    return created;
  }

  @override
  Future<Habit> update(Habit habit) async {
    final old = _record(habit.id);
    await _store.putHabit(
      HabitRecord(habit: habit, createdOn: old.createdOn, archivedOn: old.archivedOn),
      today,
    );
    return habit;
  }

  @override
  Future<Habit> archive(String habitId, {required bool archived}) async {
    final old = _record(habitId);
    final habit = old.habit.copyWith(archived: archived);
    await _store.putHabit(
      HabitRecord(habit: habit, createdOn: old.createdOn, archivedOn: archived ? dateOnly(today) : null),
      today,
    );
    return habit;
  }

  @override
  Future<void> delete(String habitId) => _store.removeHabit(habitId);
}

/// An account in Firebase. Everything is saved on the device first, so the app is
/// fast and works offline, and then sent to Firebase. [AccountSync] brings in
/// changes from other phones.
class CloudHabitRepository extends LocalHabitRepository {
  CloudHabitRepository(super._store, super._today, this._cloud, this._uid, {required this.sync});

  final CloudAccount _cloud;
  final String _uid;

  /// Fetches changes from other phones; used when the user refreshes.
  final Future<void> Function() sync;

  @override
  Future<TodaySnapshot?> fetchToday(String date) async {
    await sync();
    return null;
  }

  void _sendHabit(String id) => _cloud.saveHabit(_uid, _record(id));

  @override
  Future<void> upsertLog(String habitId, String date, int value) async {
    await super.upsertLog(habitId, date, value);
    _cloud.saveLog(_uid, date, habitId, _store.logs[date]?[habitId]);
  }

  @override
  Future<void> deleteLog(String habitId, String date) async {
    await super.deleteLog(habitId, date);
    _cloud.saveLog(_uid, date, habitId, null);
  }

  @override
  Future<Habit> create(Habit habit) async {
    final created = await super.create(habit);
    _sendHabit(created.id);
    return created;
  }

  @override
  Future<Habit> update(Habit habit) async {
    final saved = await super.update(habit);
    _sendHabit(habit.id);
    // A new target also applies to today's entry.
    final day = dayKey(today);
    final log = _store.logs[day]?[habit.id];
    if (log != null) _cloud.saveLog(_uid, day, habit.id, log);
    return saved;
  }

  @override
  Future<Habit> archive(String habitId, {required bool archived}) async {
    final saved = await super.archive(habitId, archived: archived);
    _sendHabit(habitId);
    return saved;
  }

  @override
  Future<void> delete(String habitId) async {
    final days = [
      for (final day in _store.logs.entries)
        if (day.value.containsKey(habitId)) day.key,
    ];
    await super.delete(habitId);
    _cloud.deleteHabit(_uid, habitId, days);
  }
}

/// REST implementation (`/api/today`, `/api/habits`).
///
/// Everything received is also kept in [copy], which heatmaps and insights are
/// computed from. [AccountSync] adds the days before the last six.
class RemoteHabitRepository implements HabitRepository {
  RemoteHabitRepository({required this.dio, required this.copy, required this.today, this.baseUrl = apiUrl});

  final Dio dio;
  final String baseUrl;
  final DaybookStore copy;
  final DateTime Function() today;

  /// What the server sent last, for reading without a connection.
  late final OfflineHabitRepository lastKnown = LocalHabitRepository(copy, today);

  /// Updates [copy]. The server already has the change, so a failure here must
  /// not be reported as a failed save.
  Future<void> _keep(Future<void> Function() write) async {
    try {
      await write();
    } catch (_) {}
  }

  Future<Habit> _keepHabit(Habit habit) async {
    await _keep(() => copy.mergeServer([habit], today()));
    return habit;
  }

  /// Streaks and rates come from the server, day-by-day history from [copy].
  @override
  HabitsOverview overview(List<Habit> habits, DateTime today) {
    final known = copy.history(today).overview;
    final active = habits.where((h) => !h.archived).toList();
    return HabitsOverview(
      rate30: active.isEmpty ? 0 : active.fold<double>(0, (a, h) => a + h.rate30) / active.length,
      perfectDays: known.perfectDays,
      bestStreak: habits.fold<int>(0, (a, h) => [a, h.bestStreak, h.streakBeforeToday].reduce(math.max)),
      pastWeekRatios: known.pastWeekRatios,
      pastLevels: known.pastLevels,
    );
  }

  @override
  List<int> pastLevels(Habit habit, DateTime today) => copy.history(today).levelsFor(habit.id);

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw ApiException.fromDio(e, baseUrl: baseUrl);
    }
  }

  Habit _parseHabit(Object? raw) {
    if (raw is! Map) throw const ApiException('Invalid habit response from server.');
    final root = raw.cast<String, dynamic>();
    final data = root['data'] is Map ? (root['data'] as Map).cast<String, dynamic>() : root;
    final map = data['habit'] is Map ? (data['habit'] as Map).cast<String, dynamic>() : data;
    return Habit.fromJson(map);
  }

  List<Habit> _parseList(Object? raw) {
    if (raw is List) {
      return [for (final e in raw) if (e is Map) Habit.fromJson(e.cast<String, dynamic>())];
    }
    if (raw is Map) {
      final data = raw['data'];
      if (data is List) return _parseList(data);
      final box = data is Map ? data : raw;
      final list = box['habits'] ?? box['items'];
      if (list is List) return _parseList(list);
    }
    return const [];
  }

  Map<String, int> _parseLogs(Object? raw) {
    if (raw is Map) {
      return {for (final e in raw.entries) if (e.value is num) '${e.key}': (e.value as num).toInt()};
    }
    if (raw is List) {
      return {
        for (final item in raw)
          if (item is Map && (item['habitId'] ?? item['habit_id'] ?? item['id']) != null)
            '${item['habitId'] ?? item['habit_id'] ?? item['id']}':
                ((item['value'] ?? item['count'] ?? 0) as num).toInt(),
      };
    }
    return {};
  }

  @override
  Future<TodaySnapshot?> fetchToday(String date) => _run(() async {
        final res = await dio.get<Object?>('/api/today', queryParameters: {'date': date});
        final raw = res.data;
        final TodaySnapshot snap;
        if (raw is Map) {
          final box = raw['data'] is Map ? raw['data'] as Map : raw;
          final habits = _parseList(box['habits'] ?? (raw['data'] is List ? raw['data'] : null));
          snap = TodaySnapshot(habits, _parseLogs(box['logs'] ?? box['values']));
        } else {
          snap = TodaySnapshot(_parseList(raw), const {});
        }
        await _keep(() => copy.mergeServer(snap.habits, DateTime.parse(date), values: snap.values));
        return snap;
      });

  @override
  Future<List<Habit>> fetchHabits({String query = '', HabitType? type, bool archived = false}) =>
      _run(() async {
        final q = query.trim();
        final res = await dio.get<Object?>(
          '/api/habits',
          queryParameters: {
            if (q.isNotEmpty) 'q': q,
            if (type != null) 'type': type.name,
            'archived': '$archived',
          },
        );
        final habits = _parseList(res.data);
        final complete = q.isEmpty && type == null && !archived;
        await _keep(() => copy.mergeServer(habits, today(), complete: complete));
        return habits;
      });

  @override
  Future<Habit> fetchById(String habitId) => _run(() async {
        final res = await dio.get<Object?>('/api/habits/$habitId');
        return _keepHabit(_parseHabit(res.data));
      });

  @override
  Future<void> upsertLog(String habitId, String date, int value) => _run(() async {
        await dio.put<Object?>('/api/habits/$habitId/logs/$date', data: {'value': value});
        final target = copy.habits.where((r) => r.habit.id == habitId).firstOrNull?.habit.target;
        if (target != null) await _keep(() => copy.putLog(date, habitId, LogEntry(value, target)));
      });

  @override
  Future<void> deleteLog(String habitId, String date) => _run(() async {
        await dio.delete<Object?>('/api/habits/$habitId/logs/$date');
        await _keep(() => copy.putLog(date, habitId, null));
      });

  @override
  Future<Habit> create(Habit habit) => _run(() async {
        final res = await dio.post<Object?>('/api/habits', data: habit.toJson());
        return _keepHabit(_parseHabit(res.data));
      });

  @override
  Future<Habit> update(Habit habit) => _run(() async {
        final res = await dio.put<Object?>('/api/habits/${habit.id}', data: habit.toJson());
        return _keepHabit(res.data is Map ? _parseHabit(res.data) : habit);
      });

  @override
  Future<Habit> archive(String habitId, {required bool archived}) => _run(() async {
        final res = await dio.patch<Object?>('/api/habits/$habitId', data: {'archived': archived});
        return _keepHabit(_parseHabit(res.data));
      });

  @override
  Future<void> delete(String habitId) => _run(() async {
        await dio.delete<Object?>('/api/habits/$habitId');
        await _keep(() => copy.removeHabit(habitId));
      });
}

/// In-memory sample data for demo mode and design tests.
class DemoHabitRepository extends OfflineHabitRepository {
  var _seq = 0;
  final _habits = [...HabitsSampleData.habits];
  final _values = {...HabitsSampleData.todayValues};

  @override
  DateTime get today => dateOnly(DateTime.now());

  @override
  List<Habit> habits(DateTime today) => [..._habits];

  @override
  Map<String, int> valuesOn(DateTime day) => {..._values};

  @override
  HabitsOverview overview(List<Habit> habits, DateTime today) => HabitsSampleData.overview(today);

  @override
  List<int> pastLevels(Habit habit, DateTime today) => HabitsSampleData.habitLevels(habit, today);

  @override
  Future<void> upsertLog(String habitId, String date, int value) async => _values[habitId] = value;

  @override
  Future<void> deleteLog(String habitId, String date) async => _values.remove(habitId);

  @override
  Future<Habit> create(Habit habit) async {
    final created = habit.withId('h_local_${++_seq}');
    _habits.add(created);
    return created;
  }

  @override
  Future<Habit> update(Habit habit) async {
    final i = _habits.indexWhere((h) => h.id == habit.id);
    if (i >= 0) _habits[i] = habit;
    return habit;
  }

  @override
  Future<Habit> archive(String habitId, {required bool archived}) async =>
      update((await fetchById(habitId)).copyWith(archived: archived));

  @override
  Future<void> delete(String habitId) async => _habits.removeWhere((h) => h.id == habitId);
}

final habitRepositoryProvider = Provider<HabitRepository>((ref) {
  final store = ref.watch(activeStoreProvider);
  DateTime today() => ref.read(todayProvider);
  final uid = ref.watch(authProvider.select((s) => s.isAuthenticated ? s.user!.uid : null));
  if (uid == null) {
    return store == null ? DemoHabitRepository() : LocalHabitRepository(store, today);
  }
  final cloud = ref.watch(cloudAccountProvider);
  if (cloud != null && store != null) {
    return CloudHabitRepository(store, today, cloud, uid, sync: () => ref.read(accountSyncProvider.notifier).run());
  }
  return RemoteHabitRepository(
    dio: ref.watch(apiClientProvider),
    baseUrl: ref.watch(apiBaseUrlProvider),
    copy: store ?? DaybookStore.inMemory(),
    today: today,
  );
});
