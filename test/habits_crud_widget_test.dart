import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:tubespab/core/network/api_client.dart';
import 'package:tubespab/core/network/api_config.dart';
import 'package:tubespab/core/router/app_router.dart';
import 'package:tubespab/core/router/routes.dart';
import 'package:tubespab/features/auth/data/token_storage.dart';
import 'package:tubespab/features/auth/providers/auth_providers.dart';
import 'package:tubespab/features/profile/data/profile.dart';

import 'helpers.dart';

class _FakeCrudBackend implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  bool failList = false;
  bool failDetail = false;
  bool rejectCreateValidation = false;
  String? detailOverrideName;

  final List<Map<String, dynamic>> habits = [
    {
      'id': 'h_read',
      'name': 'Read 20 pages',
      'icon': 'book',
      'color': 'lavender',
      'type': 'check',
      'target': 1,
      'schedule': {'kind': 'daily'},
      'streakBeforeToday': 11,
      'bestStreak': 21,
      'rate30': 0.93,
      'history': [true, true, true, true, true, true],
      'archived': false,
    },
    {
      'id': 'h_water',
      'name': 'Drink water',
      'icon': 'droplet',
      'color': 'sky',
      'type': 'count',
      'target': 8,
      'unit': 'glasses',
      'schedule': {'kind': 'daily'},
      'streakBeforeToday': 4,
      'bestStreak': 9,
      'rate30': 0.7,
      'history': [false, false, true, true, true, true],
      'archived': false,
    },
    {
      'id': 'h_old',
      'name': 'Archived stretch',
      'icon': 'leaf',
      'color': 'peach',
      'type': 'duration',
      'target': 10,
      'unit': 'min',
      'schedule': {'kind': 'daily'},
      'streakBeforeToday': 0,
      'bestStreak': 5,
      'rate30': 0.5,
      'history': [false, false, false, false, false, false],
      'archived': true,
    },
  ];

  final Map<String, int> logs = {'h_read': 1, 'h_water': 5};
  int _seq = 100;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? body,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    final headers = {Headers.contentTypeHeader: ['application/json']};

    if (options.path == '/api/today' && options.method == 'GET') {
      return ResponseBody.fromString(
        jsonEncode({
          'data': {
            'habits': habits,
            'logs': logs,
            'pastWeekRatios': [1.0, 0.8, 1.0, 0.6, 0.4, 1.0],
          },
        }),
        200,
        headers: headers,
      );
    }

    final logMatch = RegExp(r'^/api/habits/([^/]+)/logs/([^/]+)$').firstMatch(options.path);
    if (logMatch != null) {
      final id = logMatch.group(1)!;
      if (options.method == 'PUT') {
        logs[id] = ((options.data as Map)['value'] as num).toInt();
        return ResponseBody.fromString(jsonEncode({'ok': true}), 200, headers: headers);
      }
      if (options.method == 'DELETE') {
        logs.remove(id);
        return ResponseBody.fromString('', 204);
      }
    }

    if (options.path == '/api/habits' && options.method == 'GET') {
      if (failList) {
        return ResponseBody.fromString(
          jsonEncode({'error': 'Server temporarily offline'}),
          503,
          headers: headers,
        );
      }
      final q = (options.queryParameters['q'] ?? '').toString().toLowerCase();
      final type = options.queryParameters['type']?.toString();
      final archived = options.queryParameters['archived']?.toString() == 'true';
      final result = habits.where((h) {
        if ((h['archived'] as bool? ?? false) != archived) return false;
        if (type != null && h['type'] != type) return false;
        if (q.isNotEmpty && !(h['name'] as String).toLowerCase().contains(q)) return false;
        return true;
      }).toList();
      return ResponseBody.fromString(jsonEncode({'data': result}), 200, headers: headers);
    }

    if (options.path == '/api/habits' && options.method == 'POST') {
      if (rejectCreateValidation) {
        return ResponseBody.fromString(
          jsonEncode({
            'error': 'Invalid habit data',
            'detail': {'name': 'Name is already used by another habit'},
          }),
          422,
          headers: headers,
        );
      }
      final data = (options.data as Map).cast<String, dynamic>();
      final created = {
        ...data,
        'id': 'h_${++_seq}',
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
        return ResponseBody.fromString(
          jsonEncode({'error': 'Habit not found on server.'}),
          404,
          headers: headers,
        );
      }
      if (options.method == 'GET') {
        if (failDetail) {
          return ResponseBody.fromString(
            jsonEncode({'error': 'Detail service unavailable'}),
            500,
            headers: headers,
          );
        }
        final payload = {
          ...habits[idx],
          if (detailOverrideName != null) 'name': detailOverrideName,
        };
        return ResponseBody.fromString(jsonEncode({'data': payload}), 200, headers: headers);
      }
      if (options.method == 'PUT' || options.method == 'PATCH') {
        final data = (options.data as Map).cast<String, dynamic>();
        habits[idx] = {...habits[idx], ...data};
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

List<Override> _signedInOverrides(_FakeCrudBackend backend) {
  const user = UserProfile(
    uid: 'u_naufal',
    displayName: 'Naufal Dz',
    username: 'naufal',
    email: 'naufal@daybook.app',
  );
  return [
    apiBaseUrlProvider.overrideWithValue('https://api.daybook.test'),
    tokenStorageProvider.overrideWithValue(MemoryTokenStorage('jwt-naufal')),
    initialAuthStateProvider.overrideWithValue(
      const AuthState.authenticated(token: 'jwt-naufal', user: user),
    ),
    apiClientProvider.overrideWith((ref) {
      return createApiDio(
        baseUrl: 'https://api.daybook.test',
        readToken: () => ref.read(authProvider).token,
        onUnauthorized: () => ref.read(authProvider.notifier).handleUnauthorized(),
        adapter: backend,
      );
    }),
  ];
}

void main() {
  testWidgets('Habits list: server error shows retry and recovers, search debounces, filters isolate Today',
      (tester) async {
    final backend = _FakeCrudBackend()..failList = true;
    await pumpDaybook(tester, overrides: _signedInOverrides(backend));

    expect(find.text('1 of 2 done'), findsOneWidget);

    await tapLabel(tester, 'Habits');
    expect(find.text('Server temporarily offline'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    backend.failList = false;
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('Read 20 pages'), findsOneWidget);
    expect(find.text('Drink water'), findsOneWidget);

    final beforeSearchCount = backend.requests.length;
    await tester.enterText(find.byType(TextField).first, 'water');
    await tester.pump(const Duration(milliseconds: 100));
    expect(backend.requests.length, beforeSearchCount);

    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
    expect(backend.requests.last.queryParameters['q'], 'water');
    expect(find.text('Drink water'), findsOneWidget);
    expect(find.text('Read 20 pages'), findsNothing);

    await tester.tap(find.byTooltip('Clear search'));
    await settle(tester);
    expect(find.text('Read 20 pages'), findsOneWidget);

    await tester.tap(bySemantics('Archived'));
    await settle(tester);
    expect(backend.requests.last.queryParameters['archived'], 'true');
    expect(find.text('Archived stretch'), findsOneWidget);
    expect(find.text('Read 20 pages'), findsNothing);

    await tapLabel(tester, 'Today');
    expect(find.text('1 of 2 done'), findsOneWidget);
  });

  testWidgets('Detail by ID fetches latest from server, handles error banner and 404', (tester) async {
    final backend = _FakeCrudBackend()..detailOverrideName = 'Read 25 pages (synced)';
    final c = await pumpDaybook(tester, overrides: _signedInOverrides(backend));

    await tapLabel(tester, 'Habits');
    await tapLabel(tester, 'Read 20 pages, 12-day streak');
    expect(find.text('Read 25 pages (synced)'), findsOneWidget);

    backend.detailOverrideName = null;
    backend.failDetail = true;
    await tapLabel(tester, 'Back');
    await tapLabel(tester, 'Drink water, 4-day streak');
    expect(find.textContaining('Showing cached data.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    backend.failDetail = false;
    c.read(routerProvider).push(Routes.habitDetail('h_deleted_404'));
    await settle(tester);
    expect(find.text('Habit not found on server.'), findsOneWidget);
    expect(find.text('Back to habits'), findsOneWidget);
  });

  testWidgets('Create validates client & server 422 errors, Edit updates via PUT, Archive & Delete work',
      (tester) async {
    final backend = _FakeCrudBackend();
    await pumpDaybook(tester, overrides: _signedInOverrides(backend));

    await tapLabel(tester, 'Habits');
    await tapLabel(tester, 'New habit');

    final reqCountBefore = backend.requests.length;
    await tester.ensureVisible(find.text('Create habit'));
    await tester.tap(find.text('Create habit'));
    await tester.pump();
    expect(find.text('Give the habit a name.'), findsOneWidget);
    expect(backend.requests.length, reqCountBefore);

    backend.rejectCreateValidation = true;
    await tester.enterText(find.byType(TextFormField).first, 'Duplicate habit');
    await tester.ensureVisible(find.text('Create habit'));
    await tester.tap(find.text('Create habit'));
    await settle(tester);
    expect(find.text('Name is already used by another habit'), findsOneWidget);
    expect(find.text('New habit'), findsOneWidget);

    backend.rejectCreateValidation = false;
    await tester.enterText(find.byType(TextFormField).first, 'Meditate');
    await tester.ensureVisible(find.text('Create habit'));
    await tester.tap(find.text('Create habit'));
    await settle(tester);
    expect(backend.requests.any((r) => r.method == 'POST' && r.path == '/api/habits'), isTrue);
    expect(find.text('Meditate'), findsOneWidget);

    await tester.ensureVisible(find.text('Meditate'));
    await tester.tap(find.text('Meditate'));
    await settle(tester);
    await tapLabel(tester, 'Edit habit');
    await tester.enterText(find.byType(TextFormField).first, 'Meditate 10 min');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await settle(tester);
    expect(backend.requests.any((r) => r.method == 'PUT' && r.path.startsWith('/api/habits/')), isTrue);
    expect(find.text('Meditate 10 min'), findsOneWidget);

    await tester.ensureVisible(find.text('Archive'));
    await tester.tap(find.text('Archive'));
    await settle(tester);
    expect(backend.requests.any((r) => r.method == 'PATCH' && r.path.startsWith('/api/habits/')), isTrue);
    expect(find.text('Unarchive'), findsOneWidget);

    await tester.ensureVisible(find.text('Delete'));
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(find.textContaining('Delete “Meditate 10 min”?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await settle(tester);
    expect(backend.requests.any((r) => r.method == 'DELETE' && r.path.startsWith('/api/habits/')), isTrue);
    expect(find.text('Meditate 10 min'), findsNothing);
  });

  testWidgets('Today check-off and increment send PUT/DELETE daily log requests', (tester) async {
    final backend = _FakeCrudBackend();
    await pumpDaybook(tester, overrides: _signedInOverrides(backend));

    await tapLabel(tester, 'Undo Read 20 pages');
    expect(
      backend.requests.any((r) => r.method == 'DELETE' && r.path == '/api/habits/h_read/logs/2026-10-26'),
      isTrue,
    );
    expect(find.text('0 of 2 done'), findsOneWidget);

    await tapLabel(tester, 'Add one glass');
    expect(
      backend.requests.any((r) => r.method == 'PUT' && r.path == '/api/habits/h_water/logs/2026-10-26'),
      isTrue,
    );
    expect(find.text('6/8'), findsOneWidget);
  });

  testWidgets('Habits CRUD screens do not overflow on a 360-wide phone', (tester) async {
    final backend = _FakeCrudBackend();
    final c = await pumpDaybook(
      tester,
      size: const Size(360, 740),
      overrides: _signedInOverrides(backend),
    );
    final router = c.read(routerProvider);
    for (final route in [
      Routes.habits,
      Routes.habitNew,
      Routes.habitDetail('h_read'),
      Routes.habitEdit('h_read'),
    ]) {
      router.go(route);
      await settle(tester);
      expect(tester.takeException(), isNull, reason: route);
    }
  });
}
