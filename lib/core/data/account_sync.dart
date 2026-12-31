import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/auth_providers.dart';
import '../../features/check_in/data/journal.dart';
import '../../features/check_in/providers/check_in_providers.dart';
import '../../features/habits/data/habit_history.dart';
import '../../features/habits/providers/habits_providers.dart';
import '../../features/profile/data/profile.dart';
import '../network/api_client.dart';
import '../network/api_config.dart';
import '../network/api_exception.dart';
import '../service/firestore_sync_service.dart';
import '../utils/dates.dart';
import '../utils/format.dart';
import 'cloud_account.dart';
import 'daybook_store.dart';

/// Brings an account's full history to this phone and keeps its Firestore backup
/// complete. The state tells whether the backup is on, or for Firebase accounts
/// whether this phone is up to date.
///
/// Everything here is an extra: a failure leaves the app working with what it has.
class AccountSync extends Notifier<bool> {
  @override
  bool build() => false;

  String? get _uid {
    final auth = ref.read(authProvider);
    return auth.isAuthenticated ? auth.user!.uid : null;
  }

  /// Runs after every sign-in and app start.
  Future<void> run() async {
    // Called while the app is being built, when providers must not change yet.
    await null;
    if (!ref.mounted) return;
    state = false;
    final uid = _uid;
    final cloud = ref.read(cloudAccountProvider);
    if (cloud != null) {
      if (uid != null) state = await _syncCloud(cloud, uid);
      return;
    }
    final backup = ref.read(journalBackupProvider);
    if (uid == null) {
      await _quietly(() async => backup?.disconnect());
      return;
    }
    final store = ref.read(activeStoreProvider)!;
    final dio = ref.read(apiClientProvider);

    await _quietly(() async {
      final logs = (await dio.get<Object?>('/api/logs')).data;
      await store.mergeHistory(logs: _parseLogs(logs));
    });
    await _quietly(() async {
      final journals = (await dio.get<Object?>('/api/journals')).data;
      await store.mergeHistory(journals: _parseJournals(journals));
    });
    if (backup != null && _uid == uid) {
      await _quietly(() async {
        if (!await backup.connect(uid, () => _firebaseToken(dio)) || _uid != uid) return;
        final saved = {for (final j in await backup.fetchJournals(uid)) j.date: j};
        final missingHere = [
          for (final j in saved.values)
            if (!store.journals.containsKey(j.date)) j,
        ];
        await store.mergeHistory(journals: missingHere);
        for (final j in store.journals.values) {
          if (saved[j.date]?.sameAs(j) ?? false) continue;
          backup.backupJournal(userId: uid, journal: j).ignore();
        }
        if (ref.mounted && _uid == uid) state = true;
      });
    }
    if (!ref.mounted || _uid != uid) return;
    ref.read(habitsProvider.notifier).reload();
    ref.invalidate(todayJournalProvider);
  }

  static String _cursorKey(String uid) => 'daybook.cloud_cursor.$uid';

  Future<bool> _syncCloud(CloudAccount cloud, String uid) async {
    final store = ref.read(activeStoreProvider)!;
    final prefs = ref.read(sharedPreferencesProvider);
    try {
      for (var attempt = 0; attempt < 3; attempt++) {
        final edits = store.edits;
        // An emptied copy needs everything again.
        final cursor = store.habits.isEmpty && store.journals.isEmpty ? null : prefs?.getInt(_cursorKey(uid));
        final changes = await cloud.fetch(uid, cursor: cursor);
        if (!ref.mounted || _uid != uid) return false;
        // Something was tapped meanwhile: the answer may be older than that tap.
        if (store.edits != edits) continue;
        await store.applyCloud(habits: changes.habits, days: changes.days, journals: changes.journals);
        if (changes.cursor case final next?) await prefs?.setInt(_cursorKey(uid), next);
        if (!ref.mounted || _uid != uid) return false;
        final today = ref.read(todayProvider);
        ref.read(todayLogsProvider.notifier).replace({
          for (final e in (store.logs[dayKey(today)] ?? const <String, LogEntry>{}).entries) e.key: e.value.value,
        });
        ref.read(habitsProvider.notifier).reload();
        ref.invalidate(todayJournalProvider);
        return true;
      }
    } catch (e) {
      if (!kReleaseMode) debugPrint('[Sync] $e');
    }
    return false;
  }

  Future<String?> _moveToCloud(CloudAccount cloud, DaybookStore device, String uid) async {
    final account = ref.read(activeStoreProvider)!;
    int active(DaybookStore s) => s.habits.where((r) => !r.habit.archived).length;
    if (active(device) > 0 && active(device) + active(account) > maxActiveHabits) {
      return 'Together that is more than $maxActiveHabits active habits. Archive some habits in your account first.';
    }
    try {
      // Check-ins the account already has are kept.
      final changes = await cloud.fetch(uid);
      final known = {for (final j in changes.journals) j.date};
      await cloud.import(
        uid,
        habits: device.habits,
        logs: device.logs,
        journals: device.journals.values.where((j) => !known.contains(j.date)),
      );
      final user = ref.read(authProvider).user!;
      if (user.checkInReminder == null && device.reminder != null) {
        final saved = await cloud.updateProfile(user.copyWith(checkInReminder: device.reminder));
        ref.read(authProvider.notifier).updateUser(saved);
      }
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return "Your data couldn't be added. It is still on this phone.";
    }
    await _quietly(device.clear);
    // Fetch everything, not only what is newer than the last sync.
    await ref.read(sharedPreferencesProvider)?.remove(_cursorKey(uid));
    await run();
    return null;
  }

  /// What was entered on this phone without an account; null when there is nothing.
  ({int habits, int checkIns})? get phoneData {
    final store = ref.read(daybookStoreProvider);
    if (store == null || store.habits.isEmpty && store.journals.isEmpty) return null;
    return (habits: store.habits.length, checkIns: store.journals.length);
  }

  /// Moves [phoneData] into the signed-in account. It leaves the phone only
  /// after the server has saved everything. Returns an error message or null.
  Future<String?> movePhoneData() async {
    final device = ref.read(daybookStoreProvider);
    final uid = _uid;
    if (device == null || uid == null || phoneData == null) return null;
    final cloud = ref.read(cloudAccountProvider);
    if (cloud != null) return _moveToCloud(cloud, device, uid);
    final UserProfile user;
    try {
      const wait = Duration(minutes: 1);
      final answer = await ref.read(apiClientProvider).post<Object?>(
            '/api/import',
            data: {
              'habits': [
                for (final r in device.habits)
                  {
                    ...r.toJson(),
                    'logs': {
                      for (final day in device.logs.entries)
                        if (day.value[r.habit.id] case final entry?) day.key: entry.toJson(),
                    },
                  },
              ],
              'journals': [for (final j in device.journals.values) j.toJson()],
              'checkInReminder': device.reminder,
            },
            options: Options(sendTimeout: wait, receiveTimeout: wait),
          );
      user = UserProfile.fromJson(((answer.data! as Map)['user'] as Map).cast());
    } on DioException catch (e) {
      return ApiException.fromDio(e, baseUrl: ref.read(apiBaseUrlProvider)).message;
    } catch (_) {
      return "Your data couldn't be added. It is still on this phone.";
    }
    // If clearing fails the data is offered again; the server ignores repeats.
    await _quietly(device.clear);
    if (!ref.mounted) return null;
    ref.read(authProvider.notifier).updateUser(user);
    await run();
    return null;
  }

  /// Copies a saved check-in to the backup without making the user wait.
  void backUp(Journal journal) {
    final uid = _uid;
    if (state && uid != null) {
      ref.read(journalBackupProvider)?.backupJournal(userId: uid, journal: journal).ignore();
    }
  }

  static Future<void> _quietly(Future<void> Function() step) async {
    try {
      await step();
    } catch (_) {}
  }

  static Future<String?> _firebaseToken(Dio dio) async {
    final data = (await dio.get<Object?>('/api/auth/firebase-token')).data;
    return data is Map ? data['token'] as String? : null;
  }

  static List<Map<String, dynamic>> _list(Object? raw) {
    final data = raw is Map ? raw['data'] : null;
    return [
      if (data is List)
        for (final e in data)
          if (e is Map) e.cast<String, dynamic>(),
    ];
  }

  static List<(String, String, LogEntry)> _parseLogs(Object? raw) => [
        for (final e in _list(raw))
          (e['date'] as String, e['habitId'] as String, LogEntry(e['value'] as int, e['target'] as int)),
      ];

  static List<Journal> _parseJournals(Object? raw) => [for (final e in _list(raw)) Journal.fromJson(e)];
}

final accountSyncProvider = NotifierProvider<AccountSync, bool>(AccountSync.new);
