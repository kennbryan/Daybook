import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tubespab/core/data/account_sync.dart';
import 'package:tubespab/core/data/daybook_store.dart';
import 'package:tubespab/core/network/api_client.dart';
import 'package:tubespab/core/network/api_config.dart';
import 'package:tubespab/core/service/firestore_sync_service.dart';
import 'package:tubespab/core/service/notification_service.dart';
import 'package:tubespab/core/storage/draft_database.dart';
import 'package:tubespab/core/utils/format.dart';
import 'package:tubespab/core/utils/password.dart';
import 'package:tubespab/features/auth/data/token_storage.dart';
import 'package:tubespab/features/auth/providers/auth_providers.dart';
import 'package:tubespab/features/check_in/data/journal.dart';
import 'package:tubespab/features/check_in/providers/check_in_providers.dart';
import 'package:tubespab/features/habits/data/habit.dart';
import 'package:tubespab/features/habits/data/habit_history.dart';
import 'package:tubespab/features/habits/providers/habits_providers.dart';
import 'package:tubespab/features/insights/providers/insights_providers.dart';
import 'package:tubespab/features/profile/data/profile.dart';
import 'package:tubespab/features/quotes/data/quote_repository.dart';

import '../tool/build_hosting.dart';
import 'helpers.dart';

const _sari = UserProfile(uid: 'u_sari', displayName: 'Sari', username: 'sari');

/// Answers from [routes] ("GET /path" → JSON), 404 for the rest.
class _Server implements HttpClientAdapter {
  _Server(this.routes);
  final Map<String, Object?> routes;
  final requests = <RequestOptions>[];
  bool offline = false;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<List<int>>? b, Future<void>? c) async {
    requests.add(o);
    if (offline) throw DioException.connectionError(requestOptions: o, reason: 'offline');
    final body = routes['${o.method} ${o.path}'];
    return ResponseBody.fromString(jsonEncode(body ?? {'error': 'Not found'}), body == null ? 404 : 200, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

class _Backup implements JournalBackup {
  _Backup([Iterable<Journal> saved = const []]) : saved = {for (final j in saved) j.date: j};
  final Map<String, Journal> saved;
  String? token;

  @override
  Future<bool> connect(String uid, Future<String?> Function() fetchToken) async =>
      (token = await fetchToken()) != null;
  @override
  Future<List<Journal>> fetchJournals(String uid) async => [...saved.values];
  @override
  Future<void> backupJournal({required String userId, required Journal journal}) async => saved[journal.date] = journal;
  @override
  Future<void> disconnect() async => token = null;
}

class _Drafts implements DraftDatabase {
  final rows = <String, Map<String, dynamic>>{};

  @override
  Future<void> saveDraft({
    required String date,
    int? mood,
    int? energy,
    double sleepHours = 7.0,
    Set<String> tags = const {},
    String note = '',
  }) async =>
      rows[date] = {'mood': mood, 'energy': energy, 'sleepHours': sleepHours, 'tags': tags, 'note': note};
  @override
  Future<Map<String, dynamic>?> getDraft(String date) async => rows[date];
  @override
  Future<void> deleteDraft(String date) async => rows.remove(date);
  @override
  Object? noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Reminders implements ReminderService {
  final calls = <String>[];
  @override
  Future<bool> scheduleDailyCheckIn({required int hour, required int minute}) async {
    calls.add('$hour:$minute');
    return true;
  }

  @override
  Future<void> cancelDailyCheckIn() async => calls.add('off');
}

Journal _journal(int day, {int mood = 4}) =>
    Journal(date: '2026-10-${'$day'.padLeft(2, '0')}', mood: mood, energy: 3, sleepHours: 7);

/// A habit since 1 October, done on even days only, and a mood that follows it.
Map<String, Object?> _accountRoutes() => {
      'GET /api/today': {
        'data': {
          'habits': [
            {
              'id': 'h_walk',
              'name': 'Walk',
              'icon': 'walk',
              'color': 'mint',
              'streakBeforeToday': 0,
              'bestStreak': 1,
              'rate30': 0.5,
              'history': [true, false, true, false, true, false],
              'createdOn': '2026-10-01',
            },
          ],
          'logs': {'h_walk': 1},
        },
      },
      'GET /api/logs': {
        'data': [
          for (var d = 2; d <= 26; d += 2)
            {'habitId': 'h_walk', 'date': '2026-10-${'$d'.padLeft(2, '0')}', 'value': 1, 'target': 1},
        ],
      },
      'GET /api/journals': {
        'data': [for (var d = 12; d <= 25; d++) _journal(d, mood: d.isEven ? 5 : 2).toJson()],
      },
      'POST /api/journals': {'data': <String, Object?>{}},
      'GET /api/auth/firebase-token': {'token': 'firebase'},
    };

void main() {
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Future<ProviderContainer> signedIn(_Server server, {JournalBackup? backup}) async {
    final c = ProviderContainer(overrides: [
      clockProvider.overrideWithValue(() => designNow),
      sharedPreferencesProvider.overrideWithValue(prefs),
      daybookStoreProvider.overrideWithValue(await DaybookStore.open(prefs)),
      journalBackupProvider.overrideWithValue(backup),
      draftDatabaseProvider.overrideWithValue(_Drafts()),
      tokenStorageProvider.overrideWithValue(MemoryTokenStorage('t')),
      initialAuthStateProvider.overrideWithValue(const AuthState.authenticated(token: 't', user: _sari)),
      apiClientProvider.overrideWithValue(createApiDio(baseUrl: 'https://api.test', adapter: server)),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('insights and statistics of an account come from its own history', () async {
    final c = await signedIn(_Server(_accountRoutes()));
    await c.read(habitsProvider.notifier).refresh();
    await c.read(accountSyncProvider.notifier).run();

    final insight = c.read(insightsProvider).insight;
    expect(insight.headline, 'Your mood is higher on days you do “Walk”.');
    expect(insight.moodByHabit.single.diff, 3);
    final overview = c.read(habitsOverviewProvider);
    expect((overview.rate30, overview.bestStreak, overview.perfectDays), (0.5, 1, 13));
    expect(overview.pastLevels.where((l) => l == 3), hasLength(12));
  });

  test('two accounts and the phone itself never share data', () async {
    final device = await DaybookStore.open(prefs);
    await device.putJournal(_journal(1));
    await device.forAccount('a').putJournal(_journal(2));
    expect(device.forAccount('a').journals.keys, ['2026-10-02']);
    expect(device.forAccount('b').journals, isEmpty);
    expect((await DaybookStore.open(prefs)).journals.keys, ['2026-10-01']);
  });

  test('the backup restores missing check-ins and receives new ones', () async {
    final backup = _Backup([_journal(3)]);
    final c = await signedIn(_Server(_accountRoutes()), backup: backup);
    await c.read(accountSyncProvider.notifier).run();
    expect(c.read(accountSyncProvider), isTrue);
    expect(c.read(activeStoreProvider)!.journals, contains('2026-10-03'));
    expect(backup.saved, hasLength(15));

    c.listen(checkInProvider, (_, _) {});
    c.read(checkInProvider.notifier)
      ..setMood(5)
      ..setEnergy(5);
    expect(await c.read(checkInProvider.notifier).save(), isNull);
    expect(backup.saved, contains('2026-10-26'));
  });

  test('nothing is uploaded while the server says backups are not safe', () async {
    final backup = _Backup();
    final c = await signedIn(_Server(_accountRoutes()..remove('GET /api/auth/firebase-token')), backup: backup);
    await c.read(accountSyncProvider.notifier).run();
    c.read(accountSyncProvider.notifier).backUp(_journal(26));
    expect(c.read(accountSyncProvider), isFalse);
    expect(backup.saved, isEmpty);
  });

  test('a check-in the server refuses is not shown as saved', () async {
    final server = _Server(_accountRoutes())..offline = true;
    final c = await signedIn(server);
    c.listen(checkInProvider, (_, _) {});
    c.read(checkInProvider.notifier)
      ..setMood(5)
      ..setEnergy(5);
    expect(await c.read(checkInProvider.notifier).save(), contains("Couldn't reach the server"));
    expect(c.read(todayJournalProvider), isNull);
  });

  test('the app opens signed in without the server, and signs out when it is rejected', () async {
    SessionUserCache(prefs).write(_sari);
    final storage = MemoryTokenStorage('t');
    final session = await loadSavedSession(storage: storage, users: SessionUserCache(prefs));
    expect(session.isAuthenticated, isTrue);
    expect((await loadSavedSession(storage: MemoryTokenStorage(), users: SessionUserCache(prefs))).isAuthenticated,
        isFalse);
  });

  test('data entered without an account moves into it, and stays when that fails', () async {
    final device = await DaybookStore.open(prefs);
    await device.setProfile(name: 'Sari', reminder: '20:00');
    await device.addHabit(HabitRecord(
      habit: const Habit(id: 'local', name: 'Read', icon: 'book', color: 'sky'),
      createdOn: DateTime(2026, 10, 20),
    ));
    await device.putLog('2026-10-25', 'local', const LogEntry(1, 1));
    await device.putJournal(_journal(25));

    final server = _Server(_accountRoutes());
    final c = await signedIn(server);
    final sync = c.read(accountSyncProvider.notifier);
    expect(sync.phoneData, (habits: 1, checkIns: 1));
    expect(await sync.movePhoneData(), isNotNull);
    expect(sync.phoneData, isNotNull);

    server.routes['POST /api/import'] = {
      'user': {'uid': 'u_sari', 'displayName': 'Sari', 'username': 'sari', 'checkInReminder': '20:00'},
    };
    expect(await sync.movePhoneData(), isNull);
    final sent = server.requests.lastWhere((r) => r.path == '/api/import').data as Map;
    final habit = (sent['habits'] as List).single as Map;
    expect((habit['id'], habit['createdOn'], '${habit['logs']}'), ('local', '2026-10-20', '{2026-10-25: [1, 1]}'));
    expect(((sent['journals'] as List).single as Map)['date'], '2026-10-25');
    expect(sync.phoneData, isNull);
    expect(c.read(authProvider).user!.checkInReminder, '20:00');
    expect((await DaybookStore.open(prefs)).habits, isEmpty);
  });

  test('the privacy page on the web says the same as the app', () {
    // Git on Windows may check the page out with other line endings.
    expect(File('hosting/index.html').readAsStringSync().replaceAll('\r\n', '\n'), privacyHtml(),
        reason: 'dart run tool/build_hosting.dart');
  });

  test('a new password needs upper and lower case, a number, a symbol and 8 characters', () {
    expect(passwordProblem('Abcdef1!'), isNull);
    expect(passwordProblem('Abcde1!'), 'Use at least 8 characters.');
    expect(passwordProblem('abcdef1!'), 'Add an uppercase letter.');
    expect(passwordProblem('ABCDEF1!'), 'Add a lowercase letter.');
    expect(passwordProblem('Abcdefg!'), 'Add a number.');
    expect(passwordProblem('Abcdefg1'), 'Add a symbol like ! or @.');
    expect(passwordProblem('Abc-def 12'), 'Add a symbol like ! or @.');
    expect(passwordProblem(''), startsWith('Use at least 8 characters, with an uppercase letter,'));
  });

  test('without internet an account still shows its habits', () async {
    var c = await signedIn(_Server(_accountRoutes()));
    await c.read(habitsProvider.notifier).refresh();
    c = await signedIn(_Server(const {})..offline = true);
    await c.read(habitsProvider.notifier).refresh();
    expect(c.read(habitsProvider).single.name, 'Walk');
    expect(c.read(todayProgressProvider).perfect, isTrue);
    expect(c.read(habitsLoadProvider).hasError, isTrue);
  });

  test('release builds refuse servers without HTTPS', () {
    expect(isServerAllowed('http://10.0.2.2:8000', release: true), isFalse);
    expect(isServerAllowed('http://10.0.2.2:8000', release: false), isTrue);
    expect(isServerAllowed('https://api.example.com', release: true), isTrue);
    expect(isServerAllowed('', release: true), isFalse);
    expect(isServerAllowed('ftp://example.com', release: false), isFalse);
  });

  test('an unfinished check-in is restored, and forgotten once saved', () async {
    final drafts = _Drafts();
    Future<ProviderContainer> open() async {
      final c = ProviderContainer(overrides: [
        clockProvider.overrideWithValue(() => designNow),
        daybookStoreProvider.overrideWithValue(await DaybookStore.open(prefs)),
        draftDatabaseProvider.overrideWithValue(drafts),
      ]);
      c.listen(checkInProvider, (_, _) {});
      return c;
    }

    var c = await open();
    c.read(checkInProvider.notifier)
      ..setMood(2)
      ..setNote('Half a thought');
    c.dispose();
    expect(drafts.rows, hasLength(1));

    c = await open();
    await Future<void>.delayed(Duration.zero);
    expect((c.read(checkInProvider).mood, c.read(checkInProvider).note), (2, 'Half a thought'));
    c.read(checkInProvider.notifier).setEnergy(4);
    expect(await c.read(checkInProvider.notifier).save(), isNull);
    c.dispose();
    expect(drafts.rows, isEmpty);
  });

  test('the next reminder is today or tomorrow on the phone clock', () {
    final now = DateTime(2026, 12, 31, 20, 30);
    expect(NotificationService.nextOccurrence(now, 21, 0), DateTime(2026, 12, 31, 21));
    expect(NotificationService.nextOccurrence(now, 20, 30), DateTime(2027, 1, 1, 20, 30));
  });

  test('the quote is loaded once a day and still shows offline', () async {
    final server = _Server({
      'GET /quotes/${QuoteRepository.idForDate(designNow)}': {
        'id': QuoteRepository.idForDate(designNow),
        'quote': 'Hi',
        'author': 'A',
      },
    });
    final dio = Dio(BaseOptions(baseUrl: 'https://quotes.test'))..httpClientAdapter = server;
    final repo = CachedQuoteRepository(prefs, dio);
    await repo.quoteOfTheDay(designNow);
    expect((await repo.quoteOfTheDay(designNow)).text, 'Hi');
    expect(server.requests, hasLength(1));
    server.offline = true;
    expect((await repo.quoteOfTheDay(designNow.add(const Duration(days: 1)))).text, 'Hi');
  });

  testWidgets('the reminder setting reaches the phone', (tester) async {
    final reminders = _Reminders();
    final c = await pumpDaybook(tester, overrides: [
      daybookStoreProvider.overrideWithValue(await DaybookStore.open(prefs)),
      reminderServiceProvider.overrideWithValue(reminders),
    ]);
    expect(reminders.calls, ['off']);
    await tapLabel(tester, 'Your profile');
    await tapLabel(tester, 'Edit profile');
    await tester.enterText(find.byType(TextFormField).first, 'Sari');
    await tester.tap(find.byType(Switch));
    await settle(tester);
    await tester.ensureVisible(find.text('Save changes'));
    await settle(tester);
    await tester.tap(find.text('Save changes'));
    await settle(tester);
    expect(reminders.calls, ['off', '21:0']);
    expect(find.text('21:00'), findsOneWidget);
    expect(c.read(daybookStoreProvider)!.reminder, '21:00');
  });

  test('two years of data stay fast', () async {
    final store = await DaybookStore.open(prefs);
    final start = DateTime(2024, 10, 26);
    final habits = [
      for (var i = 0; i < 15; i++)
        Habit(id: 'h$i', name: 'Habit $i', icon: 'book', color: 'sky', createdOn: start),
    ];
    await store.mergeServer(habits, designNow);
    await store.mergeHistory(logs: [
      for (var d = 0; d < 730; d++)
        for (var i = 0; i < 15; i++)
          if ((d + i) % 5 != 0) (Fmt.isoDate(DateTime(2024, 10, 26 + d)), 'h$i', const LogEntry(1, 1)),
    ]);
    final c = ProviderContainer(overrides: [
      clockProvider.overrideWithValue(() => designNow),
      daybookStoreProvider.overrideWithValue(store),
    ]);
    addTearDown(c.dispose);
    final habit = c.read(habitsProvider).first;
    final watch = Stopwatch()..start();
    const taps = 20;
    for (var i = 0; i < taps; i++) {
      await c.read(todayLogsProvider.notifier).toggle(habit);
      c.read(habitsOverviewProvider);
      c.read(insightsProvider);
    }
    final perTap = watch.elapsedMilliseconds / taps;
    printOnFailure('per tap: $perTap ms');
    // ignore: avoid_print
    print('per tap with two years of data: $perTap ms');
    expect(perTap, lessThan(150));
  });
}
