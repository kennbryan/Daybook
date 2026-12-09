import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tubespab/core/network/api_client.dart';
import 'package:tubespab/core/network/api_config.dart';
import 'package:tubespab/core/network/api_exception.dart';
import 'package:tubespab/core/utils/format.dart';
import 'package:tubespab/features/auth/data/token_storage.dart';
import 'package:tubespab/features/auth/providers/auth_providers.dart';
import 'package:tubespab/features/habits/data/habit.dart';
import 'package:tubespab/features/habits/data/habit_repository.dart';
import 'package:tubespab/features/habits/providers/habits_providers.dart';
import 'package:tubespab/features/profile/data/profile.dart';

class _FakeHabitsServer implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  bool failNext = false;
  bool returnUnauthorized = false;
  bool rejectWithValidation = false;
  bool useListLogsFormat = false;
  bool returnUnrelatedPayload = false;

  final List<Map<String, dynamic>> habits = [
    {
      'id': 'h_1',
      'name': 'Read 20 pages',
      'icon': 'book',
      'color': 'lavender',
      'type': 'check',
      'target': 1,
      'schedule': {'kind': 'daily'},
      'streakBeforeToday': 5,
      'bestStreak': 12,
      'rate30': 0.85,
      'history': [true, true, false, true, true, true],
      'archived': false,
    },
    {
      'id': 'h_2',
      'name': 'Drink water',
      'icon': 'droplet',
      'color': 'sky',
      'type': 'count',
      'target': 8,
      'unit': 'glasses',
      'schedule': {'kind': 'daily'},
      'streakBeforeToday': 3,
      'bestStreak': 9,
      'rate30': 0.72,
      'history': [true, false, true, true, true, true],
      'archived': false,
    },
    {
      'id': 'h_3',
      'name': 'Evening journal',
      'icon': 'moon',
      'color': 'peach',
      'type': 'duration',
      'target': 15,
      'unit': 'min',
      'schedule': {'kind': 'daily'},
      'streakBeforeToday': 0,
      'bestStreak': 4,
      'rate30': 0.4,
      'history': [false, false, false, false, false, false],
      'archived': true,
    },
  ];

  final Map<String, int> todayLogs = {'h_1': 1, 'h_2': 5};
  int _nextId = 10;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? body,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    final headers = {Headers.contentTypeHeader: ['application/json']};

    if (returnUnauthorized) {
      return ResponseBody.fromString(
        jsonEncode({'error': 'Token expired'}),
        401,
        headers: headers,
      );
    }

    if (failNext) {
      failNext = false;
      return ResponseBody.fromString(
        jsonEncode({'error': 'Database unavailable'}),
        500,
        headers: headers,
      );
    }

    if (returnUnrelatedPayload) {
      return ResponseBody.fromString(
        jsonEncode({'user': {'uid': 'u_1', 'displayName': 'Naufal'}}),
        200,
        headers: headers,
      );
    }

    if (options.path == '/api/today' && options.method == 'GET') {
      final logsPayload = useListLogsFormat
          ? [for (final e in todayLogs.entries) {'habit_id': e.key, 'value': e.value}]
          : todayLogs;
      return ResponseBody.fromString(
        jsonEncode({
          'data': {'habits': habits, 'logs': logsPayload},
        }),
        200,
        headers: headers,
      );
    }

    final logMatch = RegExp(r'^/api/habits/([^/]+)/logs/([^/]+)$').firstMatch(options.path);
    if (logMatch != null) {
      final habitId = logMatch.group(1)!;
      if (options.method == 'PUT') {
        final data = (options.data as Map).cast<String, dynamic>();
        todayLogs[habitId] = (data['value'] as num).toInt();
        return ResponseBody.fromString(jsonEncode({'ok': true}), 200, headers: headers);
      }
      if (options.method == 'DELETE') {
        todayLogs.remove(habitId);
        return ResponseBody.fromString('', 204);
      }
    }

    if (options.path == '/api/habits' && options.method == 'GET') {
      final q = (options.queryParameters['q'] ?? '').toString().toLowerCase();
      final type = options.queryParameters['type']?.toString();
      final archived = options.queryParameters['archived']?.toString() == 'true';
      final filtered = habits.where((h) {
        if ((h['archived'] as bool? ?? false) != archived) return false;
        if (type != null && h['type'] != type) return false;
        if (q.isNotEmpty && !(h['name'] as String).toLowerCase().contains(q)) return false;
        return true;
      }).toList();
      return ResponseBody.fromString(jsonEncode({'data': filtered}), 200, headers: headers);
    }

    if (options.path == '/api/habits' && options.method == 'POST') {
      if (rejectWithValidation) {
        return ResponseBody.fromString(
          jsonEncode({
            'error': 'Validation failed',
            'errors': {
              'name': ['Habit name already exists'],
            },
          }),
          422,
          headers: headers,
        );
      }
      final payload = (options.data as Map).cast<String, dynamic>();
      final created = {
        ...payload,
        'id': 'h_${++_nextId}',
        'streakBeforeToday': 0,
        'bestStreak': 0,
        'rate30': 0.0,
        'history': [null, null, null, null, null, null],
        'archived': false,
      };
      habits.add(created);
      return ResponseBody.fromString(jsonEncode({'data': created}), 201, headers: headers);
    }

    final idMatch = RegExp(r'^/api/habits/([^/]+)$').firstMatch(options.path);
    if (idMatch != null) {
      final id = idMatch.group(1)!;
      final idx = habits.indexWhere((h) => h['id'] == id);
      if (idx < 0) {
        return ResponseBody.fromString(jsonEncode({'error': 'Habit not found'}), 404, headers: headers);
      }
      if (options.method == 'GET') {
        return ResponseBody.fromString(
          jsonEncode({'data': {...habits[idx], 'bestStreak': 99}}),
          200,
          headers: headers,
        );
      }
      if (options.method == 'PUT') {
        final payload = (options.data as Map).cast<String, dynamic>();
        habits[idx] = {...habits[idx], ...payload};
        return ResponseBody.fromString(jsonEncode({'data': habits[idx]}), 200, headers: headers);
      }
      if (options.method == 'PATCH') {
        final payload = (options.data as Map).cast<String, dynamic>();
        habits[idx] = {...habits[idx], ...payload};
        return ResponseBody.fromString(jsonEncode({'data': habits[idx]}), 200, headers: headers);
      }
      if (options.method == 'DELETE') {
        habits.removeAt(idx);
        return ResponseBody.fromString('', 204);
      }
    }

    return ResponseBody.fromString(jsonEncode({'error': 'Not found'}), 404, headers: headers);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  const signedInUser = UserProfile(
    uid: 'u_naufal',
    displayName: 'Naufal Dz',
    username: 'naufal',
    email: 'naufal@daybook.app',
  );

  ProviderContainer makeSignedInContainer(_FakeHabitsServer server, {MemoryTokenStorage? storage}) {
    final tokenStore = storage ?? MemoryTokenStorage('jwt-naufal-1');
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 10, 26, 20)),
        apiBaseUrlProvider.overrideWithValue('https://api.daybook.test'),
        tokenStorageProvider.overrideWithValue(tokenStore),
        initialAuthStateProvider.overrideWithValue(
          const AuthState.authenticated(token: 'jwt-naufal-1', user: signedInUser),
        ),
        apiClientProvider.overrideWith((ref) {
          return createApiDio(
            baseUrl: 'https://api.daybook.test',
            readToken: () => ref.read(authProvider).token,
            onUnauthorized: () => ref.read(authProvider.notifier).handleUnauthorized(),
            adapter: server,
          );
        }),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  group('Habit JSON serialization', () {
    test('parses camelCase, snake_case, int id, and schedule variants', () {
      final h = Habit.fromJson({
        'id': 42,
        'name': 'Morning run',
        'icon': 'walk',
        'color': 'mint',
        'type': 'duration',
        'target': 30,
        'unit': 'min',
        'schedule': {'kind': 'times_per_week', 'times_per_week': 4},
        'reminder_time': '06:30',
        'streak_before_today': 7,
        'best_streak': 14,
        'rate_30': 0.82,
        'history': [1, 0, true, false, null, 'true'],
        'is_archived': 1,
      });

      expect(h.id, '42');
      expect(h.name, 'Morning run');
      expect(h.type, HabitType.duration);
      expect(h.target, 30);
      expect(h.unit, 'min');
      expect(h.schedule.kind, ScheduleKind.timesPerWeek);
      expect(h.schedule.timesPerWeek, 4);
      expect(h.reminderTime, '06:30');
      expect(h.streakBeforeToday, 7);
      expect(h.bestStreak, 14);
      expect(h.rate30, 0.82);
      expect(h.history, [true, false, true, false, null, true]);
      expect(h.archived, isTrue);
    });

    test('falls back safely on minimal JSON payload', () {
      final h = Habit.fromJson({'id': 'h_min', 'name': 'Breathe'});
      expect(h.icon, 'book');
      expect(h.color, 'lavender');
      expect(h.type, HabitType.check);
      expect(h.target, 1);
      expect(h.schedule.kind, ScheduleKind.daily);
      expect(h.archived, isFalse);
    });
  });

  group('RemoteHabitRepository & Providers', () {
    test('fetchToday loads habits, logs (Map & List), ratios, and attaches Bearer token', () async {
      final server = _FakeHabitsServer();
      final c = makeSignedInContainer(server);

      await c.read(habitsProvider.notifier).refresh();
      expect(c.read(habitsProvider).length, 3);
      expect(c.read(activeHabitsProvider).length, 2);
      expect(c.read(todayLogsProvider), {'h_1': 1, 'h_2': 5});
      expect(c.read(habitsLoadProvider), const AsyncData<void>(null));

      final req = server.requests.last;
      expect(req.path, '/api/today');
      expect(req.queryParameters['date'], '2026-10-26');
      expect(req.headers['Authorization'], 'Bearer jwt-naufal-1');

      server.useListLogsFormat = true;
      await c.read(habitsProvider.notifier).refresh();
      expect(c.read(todayLogsProvider), {'h_1': 1, 'h_2': 5});
    });

    test('refresh settles habitsLoadProvider to AsyncData when demo or unrelated payload', () async {
      final demoContainer = ProviderContainer(
        overrides: [clockProvider.overrideWithValue(() => DateTime(2026, 10, 26, 20))],
      );
      addTearDown(demoContainer.dispose);
      await demoContainer.read(habitsProvider.notifier).refresh();
      expect(demoContainer.read(habitsLoadProvider), const AsyncData<void>(null));

      final server = _FakeHabitsServer()..returnUnrelatedPayload = true;
      final c = makeSignedInContainer(server);
      await c.read(habitsProvider.notifier).refresh();
      expect(c.read(habitsProvider), isEmpty);
      expect(c.read(habitsLoadProvider), const AsyncData<void>(null));
    });

    test('fetchHabits sends search query, type, and archived query params', () async {
      final server = _FakeHabitsServer();
      final c = makeSignedInContainer(server);

      final listCtrl = c.read(habitListProvider.notifier);
      await listCtrl.setQuery('water');
      expect(server.requests.last.path, '/api/habits');
      expect(server.requests.last.queryParameters['q'], 'water');
      expect(server.requests.last.queryParameters['archived'], 'false');
      expect(c.read(habitListProvider).habits.map((h) => h.id), ['h_2']);

      await listCtrl.setQuery('');
      await listCtrl.setType(HabitType.check);
      expect(server.requests.last.queryParameters['type'], 'check');
      expect(c.read(habitListProvider).habits.map((h) => h.id), ['h_1']);

      await listCtrl.setArchivedOnly(true);
      expect(server.requests.last.queryParameters['archived'], 'true');
      expect(c.read(habitListProvider).habits.map((h) => h.id), ['h_3']);
    });

    test('fetchById returns fresh server habit and throws 404 when missing', () async {
      final server = _FakeHabitsServer();
      final c = makeSignedInContainer(server);

      final fresh = await c.read(habitDetailProvider('h_1').future);
      expect(fresh.bestStreak, 99);
      expect(server.requests.any((r) => r.method == 'GET' && r.path == '/api/habits/h_1'), isTrue);

      await expectLater(
        () => c.read(habitRepositoryProvider).fetchById('h_missing'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 404)),
      );
    });

    test('CRUD create (with 422 fieldErrors), update, archive, delete & rollback', () async {
      final server = _FakeHabitsServer();
      final c = makeSignedInContainer(server);
      await c.read(habitsProvider.notifier).refresh();
      final ctrl = c.read(habitsProvider.notifier);

      server.rejectWithValidation = true;
      final valErr = await ctrl.create(
        const Habit(id: '', name: 'Read 20 pages', icon: 'book', color: 'lavender'),
      );
      expect(valErr, 'Validation failed');
      expect(ctrl.lastFieldErrors['name'], 'Habit name already exists');

      server.rejectWithValidation = false;
      expect(
        await ctrl.create(const Habit(id: '', name: 'Meditate', icon: 'leaf', color: 'mint')),
        isNull,
      );
      final created = c.read(habitsProvider).firstWhere((h) => h.name == 'Meditate');
      expect(created.id, startsWith('h_'));

      expect(await ctrl.update(created.copyWith(name: 'Meditate 10 min')), isNull);
      expect(c.read(habitsProvider.notifier).byId(created.id)?.name, 'Meditate 10 min');

      expect(await ctrl.setArchived(created.id, archived: true), isNull);
      expect(c.read(habitsProvider.notifier).byId(created.id)?.archived, isTrue);

      server.failNext = true;
      final delErr = await ctrl.delete(created.id);
      expect(delErr, 'Database unavailable');
      expect(c.read(habitsProvider.notifier).byId(created.id), isNotNull);

      expect(await ctrl.delete(created.id), isNull);
      expect(c.read(habitsProvider.notifier).byId(created.id), isNull);
    });

    test('daily logs upsert/delete and rollback with ApiException message', () async {
      final server = _FakeHabitsServer();
      final c = makeSignedInContainer(server);
      await c.read(habitsProvider.notifier).refresh();
      final h1 = c.read(habitsProvider).firstWhere((h) => h.id == 'h_1');
      final h2 = c.read(habitsProvider).firstWhere((h) => h.id == 'h_2');
      final logCtrl = c.read(todayLogsProvider.notifier);

      expect(await logCtrl.toggle(h1), isNull);
      expect(server.requests.last.method, 'DELETE');
      expect(server.requests.last.path, '/api/habits/h_1/logs/2026-10-26');
      expect(c.read(todayLogsProvider)['h_1'], 0);

      expect(await logCtrl.increment(h2), isNull);
      expect(server.requests.last.method, 'PUT');
      expect(server.requests.last.path, '/api/habits/h_2/logs/2026-10-26');
      expect((server.requests.last.data as Map)['value'], 6);

      server.failNext = true;
      final err = await logCtrl.increment(h2);
      expect(err, 'Database unavailable');
      expect(c.read(todayLogsProvider)['h_2'], 6);
    });

    test('HTTP 401 clears auth session and deletes stored token', () async {
      final server = _FakeHabitsServer()..returnUnauthorized = true;
      final storage = MemoryTokenStorage('jwt-naufal-1');
      final c = makeSignedInContainer(server, storage: storage);

      await expectLater(
        () => c.read(habitRepositoryProvider).fetchHabits(),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401)),
      );
      expect(c.read(authProvider).isAuthenticated, isFalse);
      expect(c.read(authProvider).sessionExpired, isTrue);
      expect(storage.value, isNull);
    });
  });
}
