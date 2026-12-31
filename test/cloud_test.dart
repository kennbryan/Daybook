// Accounts in Firebase, with a stand-in for Firebase itself. Access rules are
// checked by Firestore, see firestore.rules.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tubespab/core/data/account_sync.dart';
import 'package:tubespab/core/data/cloud_account.dart';
import 'package:tubespab/core/data/daybook_store.dart';
import 'package:tubespab/core/network/api_exception.dart';
import 'package:tubespab/core/router/app_router.dart';
import 'package:tubespab/core/router/routes.dart';
import 'package:tubespab/core/service/firebase_account.dart';
import 'package:tubespab/core/utils/format.dart';
import 'package:tubespab/features/auth/data/auth_repository.dart';
import 'package:tubespab/features/auth/data/token_storage.dart';
import 'package:tubespab/features/auth/providers/auth_providers.dart';
import 'package:tubespab/features/check_in/data/journal.dart';
import 'package:tubespab/features/check_in/providers/check_in_providers.dart';
import 'package:tubespab/features/habits/data/habit.dart';
import 'package:tubespab/features/habits/data/habit_history.dart';
import 'package:tubespab/features/habits/providers/habits_providers.dart';
import 'package:tubespab/features/profile/data/profile.dart';

import 'helpers.dart';

/// What Firebase stores. Several [_Phone]s can share one.
class _Cloud {
  final passwords = <String, String>{};
  final profiles = <String, UserProfile>{};
  final habits = <String, HabitRecord>{};
  final days = <String, ({int at, Map<String, LogEntry> values})>{};
  final journals = <String, ({int at, Journal journal})>{};
  var clock = 0;
}

class _Phone implements CloudAccount {
  _Phone(this.cloud);
  final _Cloud cloud;
  final cursors = <int?>[];
  final _waiting = <void Function()>[];
  bool offline = false;
  Future<void> Function()? duringFetch;
  static const _noInternet = ApiException("Couldn't connect.");

  void _send(void Function() change) => offline ? _waiting.add(change) : change();
  void reconnect() {
    offline = false;
    for (final change in _waiting) {
      change();
    }
    _waiting.clear();
  }

  @override
  void prepare() {}
  @override
  bool get resetsByLink => true;
  final resets = <String>[];
  @override
  Future<void> requestPasswordReset(String email) async => resets.add(email);
  @override
  Future<AuthSession> register(
      {required String displayName, required String username, required String email, required String password}) async {
    cloud.passwords[email] = password;
    final user = UserProfile(
        uid: 'u_$username', displayName: displayName, username: username, email: email, checkInReminder: null);
    cloud.profiles[email] = user;
    return AuthSession(token: 't', user: user);
  }

  @override
  Future<AuthSession> login({required String email, required String password}) async =>
      cloud.passwords[email] == password
          ? AuthSession(token: 't', user: cloud.profiles[email]!)
          : throw FirebaseAccount.authError('invalid-credential');
  @override
  Future<UserProfile?> me(String token) async => cloud.profiles.values.firstOrNull;
  @override
  Future<void> logout(String token) async {}
  @override
  Future<UserProfile> updateProfile(UserProfile p) async => cloud.profiles[p.email!] = p;
  @override
  Future<UserProfile> fetchProfile() async => cloud.profiles.values.first;
  @override
  Future<void> deleteAccount(String token, {required String password}) async => cloud.habits.clear();

  @override
  Future<CloudChanges> fetch(String uid, {int? cursor}) async {
    if (offline) throw _noInternet;
    cursors.add(cursor);
    bool isNew(int at) => cursor == null || at > cursor;
    final answer = CloudChanges(
      habits: [...cloud.habits.values],
      days: {
        for (final d in cloud.days.entries)
          if (isNew(d.value.at)) d.key: {...d.value.values},
      },
      journals: [
        for (final j in cloud.journals.values)
          if (isNew(j.at)) j.journal,
      ],
      cursor: cloud.clock,
    );
    final hook = duringFetch;
    duringFetch = null;
    await hook?.call();
    return answer;
  }

  void _day(String day, void Function(Map<String, LogEntry>) change) {
    final values = {...?cloud.days[day]?.values};
    change(values);
    cloud.days[day] = (at: ++cloud.clock, values: values);
  }

  @override
  void saveHabit(String uid, HabitRecord record) => _send(() => cloud.habits[record.habit.id] = record);
  @override
  void deleteHabit(String uid, String habitId, List<String> days) => _send(() {
        cloud.habits.remove(habitId);
        for (final d in days) {
          _day(d, (v) => v.remove(habitId));
        }
      });
  @override
  void saveLog(String uid, String day, String habitId, LogEntry? entry) =>
      _send(() => _day(day, (v) => entry == null ? v.remove(habitId) : v[habitId] = entry));
  @override
  void saveJournal(String uid, Journal journal) =>
      _send(() => cloud.journals[journal.date] = (at: ++cloud.clock, journal: journal));

  @override
  Future<void> import(String uid,
      {required List<HabitRecord> habits, required HabitLogs logs, required Iterable<Journal> journals}) async {
    if (offline) throw _noInternet;
    for (final h in habits) {
      saveHabit(uid, h);
    }
    for (final d in logs.entries) {
      _day(d.key, (v) => v.addAll(d.value));
    }
    for (final j in journals) {
      saveJournal(uid, j);
    }
  }

  @override
  Object? noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

const _read = Habit(id: '', name: 'Read', icon: 'book', color: 'sky');
const _email = 'sari@example.com';

void main() {
  Future<ProviderContainer> open(_Phone phone) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [
      clockProvider.overrideWithValue(() => designNow),
      cloudAccountProvider.overrideWithValue(phone),
      sharedPreferencesProvider.overrideWithValue(prefs),
      daybookStoreProvider.overrideWithValue(await DaybookStore.open(prefs)),
      tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
    ]);
    addTearDown(c.dispose);
    c.listen(habitsProvider, (_, _) {});
    c.listen(todayLogsProvider, (_, _) {});
    return c;
  }

  Future<ProviderContainer> signUp(_Phone phone) async {
    final c = await open(phone);
    await c
        .read(authProvider.notifier)
        .register(displayName: 'Sari', username: 'sari', email: _email, password: 'Password-1!');
    return c;
  }

  Future<ProviderContainer> signIn(_Phone phone) async {
    final c = await open(phone);
    await c.read(authProvider.notifier).login(email: _email, password: 'Password-1!');
    await c.read(accountSyncProvider.notifier).run();
    return c;
  }

  Future<bool> sync(ProviderContainer c) async {
    await c.read(accountSyncProvider.notifier).run();
    return c.read(accountSyncProvider);
  }

  Future<void> checkIn(ProviderContainer c, int mood) async {
    final sub = c.listen(checkInProvider, (_, _) {});
    c.read(checkInProvider.notifier)
      ..setMood(mood)
      ..setEnergy(3);
    expect(await c.read(checkInProvider.notifier).save(), isNull);
    sub.close();
  }

  test('two phones with one account see the same habits, progress and check-ins', () async {
    final cloud = _Cloud();
    final a = await signUp(_Phone(cloud));
    expect(await a.read(habitsProvider.notifier).create(_read), isNull);
    final habit = a.read(habitsProvider).single;
    await a.read(todayLogsProvider.notifier).toggle(habit);
    await checkIn(a, 4);

    final b = await signIn(_Phone(cloud));
    expect(b.read(habitsProvider).single.name, 'Read');
    expect(b.read(todayProgressProvider).perfect, isTrue);
    expect(b.read(todayJournalProvider)!.mood, 4);

    // Undone, renamed and deleted on one phone, then on the other.
    await b.read(todayLogsProvider.notifier).toggle(habit);
    await b.read(habitsProvider.notifier).update(habit.copyWith(name: 'Read more'));
    expect(await sync(a), isTrue);
    expect((a.read(habitsProvider).single.name, a.read(todayProgressProvider).done), ('Read more', 0));
    await a.read(habitsProvider.notifier).delete(habit.id);
    await sync(b);
    expect(b.read(habitsProvider), isEmpty);
  });

  test('works offline and catches up later', () async {
    final cloud = _Cloud();
    final phone = _Phone(cloud);
    final a = await signUp(phone);
    phone.offline = true;
    expect(await a.read(habitsProvider.notifier).create(_read), isNull);
    await a.read(todayLogsProvider.notifier).toggle(a.read(habitsProvider).single);
    expect(await sync(a), isFalse);
    expect(a.read(todayProgressProvider).perfect, isTrue);
    expect(cloud.habits, isEmpty);

    phone.reconnect();
    expect(await sync(a), isTrue);
    expect(a.read(todayProgressProvider).perfect, isTrue);
    expect((await signIn(_Phone(cloud))).read(todayProgressProvider).perfect, isTrue);
  });

  test('a tap while syncing is not undone by the older answer', () async {
    final phone = _Phone(_Cloud());
    final a = await signUp(phone);
    await a.read(habitsProvider.notifier).create(_read);
    phone.duringFetch = () => a.read(todayLogsProvider.notifier).toggle(a.read(habitsProvider).single);
    expect(await sync(a), isTrue);
    expect(a.read(todayProgressProvider).perfect, isTrue);
  });

  test('after the first sync only changes are fetched', () async {
    final cloud = _Cloud();
    final phone = _Phone(cloud);
    final a = await signUp(phone);
    await a.read(habitsProvider.notifier).create(_read);
    await checkIn(a, 4);
    await sync(a);
    phone.cursors.clear();
    await sync(a);
    expect(phone.cursors, [cloud.clock]);
  });

  test('data from before signing up moves along, and the account keeps its own check-in', () async {
    final cloud = _Cloud();
    final phone = _Phone(cloud);
    final a = await signUp(phone);
    await checkIn(a, 5);
    final device = a.read(daybookStoreProvider)!;
    await device.setProfile(name: 'Sari', reminder: '20:00');
    await device.addHabit(HabitRecord(habit: _read.withId('local'), createdOn: DateTime(2026, 10, 20)));
    await device.putLog('2026-10-25', 'local', const LogEntry(1, 1));
    for (final day in ['2026-10-25', '2026-10-26']) {
      await device.putJournal(Journal(date: day, mood: 1, energy: 1, sleepHours: 6));
    }
    final move = a.read(accountSyncProvider.notifier).movePhoneData;
    phone.offline = true;
    expect(await move(), isNotNull);
    expect(device.habits, hasLength(1));
    phone.offline = false;
    expect(await move(), isNull);
    expect(device.habits, isEmpty);
    expect(a.read(habitsProvider).single.streakBeforeToday, 1);
    expect((cloud.journals['2026-10-25']!.journal.mood, cloud.journals['2026-10-26']!.journal.mood), (1, 5));
    expect(a.read(authProvider).user!.checkInReminder, '20:00');
  });

  test('sign-in problems are explained, and wrong emails and passwords look the same', () {
    expect(FirebaseAccount.authError('user-not-found').message, FirebaseAccount.authError('wrong-password').message);
    expect(FirebaseAccount.authError('email-already-in-use').fieldErrors, contains('email'));
    expect(FirebaseAccount.authError('network-request-failed').message, contains('internet'));
    expect(FirebaseAccount.authError('internal-error').message, isNot(contains('internal')));
  });

  testWidgets('a password is reset through the link in the email', (tester) async {
    final phone = _Phone(_Cloud());
    final c = await pumpDaybook(tester, size: const Size(360, 740), overrides: [
      cloudAccountProvider.overrideWithValue(phone),
      daybookStoreProvider.overrideWithValue(DaybookStore.inMemory()),
      tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
    ]);
    c.read(routerProvider).go(Routes.profile);
    await settle(tester);
    await tester.tap(find.text('Sign in or create account'));
    await settle(tester);
    expect(find.textContaining('Server:'), findsNothing);
    await tester.tap(find.text('Forgot password?'));
    await settle(tester);
    await tester.enterText(find.byKey(const ValueKey('email')), _email);
    await tester.tap(find.text('Send link'));
    await settle(tester);
    expect(phone.resets, [_email]);
    expect(find.textContaining('an email with a link is on its way'), findsOneWidget);
    await tester.tap(find.text('Back to sign in'));
    await settle(tester);
    expect(find.text('Forgot password?'), findsOneWidget);
  });
}
