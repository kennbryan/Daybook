import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/providers/auth_providers.dart';
import 'habit.dart';
import 'habits_sample_data.dart';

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
  Future<List<Habit>> fetchHabits({String query = '', HabitType? type, bool archived = false});
  Future<Habit> fetchById(String habitId);
  Future<void> upsertLog(String habitId, String date, int value);
  Future<void> deleteLog(String habitId, String date);
  Future<Habit> create(Habit habit);
  Future<Habit> update(Habit habit);
  Future<Habit> archive(String habitId, {required bool archived});
  Future<void> delete(String habitId);
}

class RemoteHabitRepository implements HabitRepository {
  RemoteHabitRepository({required this.dio, this.baseUrl = apiUrl});

  final Dio dio;
  final String baseUrl;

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
        if (raw is! Map) return TodaySnapshot(_parseList(raw), const {});
        final box = raw['data'] is Map ? raw['data'] as Map : raw;
        final habits = _parseList(box['habits'] ?? (raw['data'] is List ? raw['data'] : null));
        return TodaySnapshot(habits, _parseLogs(box['logs'] ?? box['values']));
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
        return _parseList(res.data);
      });

  @override
  Future<Habit> fetchById(String habitId) => _run(() async {
        final res = await dio.get<Object?>('/api/habits/$habitId');
        return _parseHabit(res.data);
      });

  @override
  Future<void> upsertLog(String habitId, String date, int value) =>
      _run(() => dio.put<Object?>('/api/habits/$habitId/logs/$date', data: {'value': value}));

  @override
  Future<void> deleteLog(String habitId, String date) =>
      _run(() => dio.delete<Object?>('/api/habits/$habitId/logs/$date'));

  @override
  Future<Habit> create(Habit habit) => _run(() async {
        final res = await dio.post<Object?>('/api/habits', data: habit.toJson());
        return _parseHabit(res.data);
      });

  @override
  Future<Habit> update(Habit habit) => _run(() async {
        final res = await dio.put<Object?>('/api/habits/${habit.id}', data: habit.toJson());
        return res.data is Map ? _parseHabit(res.data) : habit;
      });

  @override
  Future<Habit> archive(String habitId, {required bool archived}) => _run(() async {
        final res = await dio.patch<Object?>('/api/habits/$habitId', data: {'archived': archived});
        return _parseHabit(res.data);
      });

  @override
  Future<void> delete(String habitId) => _run(() => dio.delete<Object?>('/api/habits/$habitId'));
}

/// Local, in-memory implementation (sample data).
class DemoHabitRepository implements HabitRepository {
  final List<Habit> _items = List.of(HabitsSampleData.habits);
  var _seq = 0;

  @override
  Future<TodaySnapshot?> fetchToday(String date) async => null;

  @override
  Future<List<Habit>> fetchHabits({String query = '', HabitType? type, bool archived = false}) async {
    final q = query.trim().toLowerCase();
    return _items.where((h) => h.archived == archived && (type == null || h.type == type) && h.name.toLowerCase().contains(q)).toList();
  }

  @override
  Future<Habit> fetchById(String habitId) async {
    for (final h in _items) {
      if (h.id == habitId) return h;
    }
    throw const ApiException('This habit no longer exists.', statusCode: 404);
  }

  @override
  Future<void> upsertLog(String habitId, String date, int value) async {}

  @override
  Future<void> deleteLog(String habitId, String date) async {}

  @override
  Future<Habit> create(Habit habit) async {
    final created = Habit(
      id: 'h_local_${++_seq}',
      name: habit.name,
      icon: habit.icon,
      color: habit.color,
      type: habit.type,
      target: habit.target,
      unit: habit.unit,
      schedule: habit.schedule,
    );
    _items.add(created);
    return created;
  }

  @override
  Future<Habit> update(Habit habit) async {
    final i = _items.indexWhere((h) => h.id == habit.id);
    if (i >= 0) _items[i] = habit;
    return habit;
  }

  @override
  Future<Habit> archive(String habitId, {required bool archived}) async {
    final i = _items.indexWhere((h) => h.id == habitId);
    if (i < 0) throw const ApiException('This habit no longer exists.', statusCode: 404);
    return _items[i] = _items[i].copyWith(archived: archived);
  }

  @override
  Future<void> delete(String habitId) async => _items.removeWhere((h) => h.id == habitId);
}

final habitRepositoryProvider = Provider<HabitRepository>((ref) {
  if (!ref.watch(authProvider.select((s) => s.isAuthenticated))) {
    return DemoHabitRepository();
  }
  return RemoteHabitRepository(
    dio: ref.watch(apiClientProvider),
    baseUrl: ref.watch(apiBaseUrlProvider),
  );
});
