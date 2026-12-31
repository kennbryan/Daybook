import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/providers/auth_providers.dart';
import '../../features/check_in/data/journal.dart';
import '../../features/habits/data/habit.dart';
import '../../features/habits/data/habit_history.dart';
import '../../features/habits/data/habit_timer.dart';
import '../utils/dates.dart';

/// Everything the user enters, kept on the device as one JSON document.
///
/// Reads are synchronous because the document is loaded before the first frame.
/// Writes run one at a time and only become visible once they are on disk.
class DaybookStore {
  DaybookStore._(this._prefs, this._key, this._data);

  /// Keeps everything in memory only.
  DaybookStore.inMemory() : this._(null, storageKey, const _Data());

  static const storageKey = 'daybook.v1';

  /// Unreadable data is moved here instead of being overwritten.
  static String damagedKeyFor(String key) => '$key.damaged';
  static final damagedKey = damagedKeyFor(storageKey);

  final SharedPreferences? _prefs;
  final String _key;
  _Data _data;
  Future<void> _tail = Future.value();

  /// Counts what the user changed here, to notice changes made during a sync.
  int get edits => _edits;
  var _edits = 0;
  HabitHistory? _history;

  static Future<DaybookStore> open([SharedPreferences? prefs]) async =>
      _load(prefs ?? await SharedPreferences.getInstance(), storageKey);

  /// The separate copy kept for a signed-in account, so accounts on one phone
  /// never see each other's data.
  DaybookStore forAccount(String uid) {
    final prefs = _prefs;
    return prefs == null ? DaybookStore.inMemory() : _load(prefs, '$storageKey.account.$uid');
  }

  static DaybookStore _load(SharedPreferences prefs, String key) {
    final raw = prefs.getString(key);
    if (raw == null) return DaybookStore._(prefs, key, const _Data());
    try {
      return DaybookStore._(prefs, key, _Data.fromJson(jsonDecode(raw) as Map<String, dynamic>));
    } catch (_) {
      prefs.setString(damagedKeyFor(key), raw).ignore();
      return DaybookStore._(prefs, key, const _Data());
    }
  }

  String get name => _data.name;

  /// Check-in reminder as "HH:mm", or null when it is off.
  String? get reminder => _data.reminder;

  List<HabitRecord> get habits => _data.habits;
  HabitLogs get logs => _data.logs;

  /// Check-ins by day key.
  Map<String, Journal> get journals => _data.journals;

  /// Reused until the data or the day changes, so its statistics are computed once.
  HabitHistory history(DateTime today) {
    final day = dateOnly(today);
    final cached = _history;
    if (cached != null && cached.today == day) return cached;
    return _history = HabitHistory(records: habits, logs: logs, today: day);
  }

  Future<void> setProfile({required String name, required String? reminder}) =>
      _update((d) => d.copyWith(name: name, reminder: () => reminder));

  Future<void> addHabit(HabitRecord record) => _update((d) => d.copyWith(habits: [...d.habits, record]));

  /// Replaces a habit's record. [today]'s log follows a changed target; older
  /// logs keep the target they were made with.
  Future<void> putHabit(HabitRecord record, DateTime today) => _update((d) {
        final id = record.habit.id;
        if (!d.habits.any((r) => r.habit.id == id)) throw StateError('Unknown habit $id');
        final log = d.logs[dayKey(today)]?[id];
        return d.copyWith(
          habits: [for (final r in d.habits) r.habit.id == id ? record : r],
          logs: log == null ? null : d.logsWith(dayKey(today), id, LogEntry(log.value, record.habit.target)),
        );
      });

  Future<void> removeHabit(String id) => _update((d) => d.copyWith(
        habits: d.habits.where((r) => r.habit.id != id).toList(),
        logs: {
          for (final day in d.logs.entries)
            if (day.value.keys.any((k) => k != id)) day.key: {...day.value}..remove(id),
        },
      ));

  /// Stores a day's value for a habit; null removes it.
  Future<void> putLog(String day, String habitId, LogEntry? entry) =>
      _update((d) => d.copyWith(logs: d.logsWith(day, habitId, entry)));

  Future<void> putJournal(Journal journal) =>
      _update((d) => d.copyWith(journals: {...d.journals, journal.date: journal}));

  /// Merges habits received from the server, with their recent history, into
  /// this copy. [values] are the logs of [today]; null leaves them unchanged.
  /// With [complete], active habits missing from [habits] are dropped.
  Future<void> mergeServer(
    List<Habit> habits,
    DateTime today, {
    Map<String, int>? values,
    bool complete = false,
  }) =>
      _update((d) {
        final day = dateOnly(today);
        final incoming = {for (final h in habits) h.id: h};
        final records = <HabitRecord>[
          for (final r in d.habits)
            if (incoming.containsKey(r.habit.id))
              _merged(incoming.remove(r.habit.id)!, r, day)
            else if (!complete || r.habit.archived)
              r,
          for (final h in incoming.values) _merged(h, null, day),
        ];
        final logs = {...d.logs};
        void put(DateTime on, String id, LogEntry entry) {
          final key = dayKey(on);
          logs[key] = {...?logs[key], id: entry};
        }

        for (final h in habits) {
          for (var i = 0; i < h.history.length; i++) {
            final done = h.history[i];
            if (done == null) continue;
            final on = addDays(day, i - h.history.length);
            // Keep a stored partial value ("3 of 8") when it agrees with the server.
            if (logs[dayKey(on)]?[h.id]?.done == done) continue;
            put(on, h.id, LogEntry(done ? h.target : 0, h.target));
          }
          if (values != null) put(day, h.id, LogEntry(values[h.id] ?? 0, h.target));
        }
        return d.copyWith(habits: records, logs: logs);
      });

  /// Adds an account's older days. What the server sends wins over this copy.
  Future<void> mergeHistory({
    List<(String day, String habitId, LogEntry entry)> logs = const [],
    List<Journal> journals = const [],
  }) async {
    if (logs.isEmpty && journals.isEmpty) return;
    await _update((d) {
      final days = {for (final e in d.logs.entries) e.key: {...e.value}};
      for (final (day, id, entry) in logs) {
        (days[day] ??= {})[id] = entry;
      }
      return d.copyWith(logs: days, journals: {...d.journals, for (final j in journals) j.date: j});
    });
  }

  /// Takes over what Firebase sent: all [habits], and the given days and check-ins.
  Future<void> applyCloud({
    required List<HabitRecord> habits,
    required HabitLogs days,
    required List<Journal> journals,
  }) =>
      _update((d) {
        final ids = {for (final r in habits) r.habit.id};
        final logs = {...d.logs, ...days};
        return d.copyWith(
          habits: habits,
          logs: {
            for (final day in logs.entries)
              if (day.value.keys.any(ids.contains))
                day.key: {
                  for (final e in day.value.entries)
                    if (ids.contains(e.key)) e.key: e.value,
                },
          },
          journals: {...d.journals, for (final j in journals) j.date: j},
        );
      }, isEdit: false);

  /// Removes everything, for a deleted account.
  Future<void> clear() async {
    await _update((_) => const _Data());
    await _prefs?.remove(_key);
    await saveTimer(null);
  }

  String get _timerKey => '$_key.timer';

  /// The habit timer that is running or paused on this phone.
  HabitTimer? get timer {
    final raw = _prefs?.getString(_timerKey);
    if (raw == null) return null;
    try {
      return HabitTimer.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveTimer(HabitTimer? timer) async {
    if (timer == null) {
      await _prefs?.remove(_timerKey);
    } else {
      await _prefs?.setString(_timerKey, jsonEncode(timer.toJson()));
    }
  }

  static HabitRecord _merged(Habit h, HabitRecord? old, DateTime today) {
    var start = h.createdOn ?? old?.createdOn ?? today;
    final first = h.history.indexWhere((e) => e != null);
    if (first >= 0) {
      final day = addDays(today, first - h.history.length);
      if (day.isBefore(start)) start = day;
    }
    return HabitRecord(
      habit: h,
      createdOn: start,
      archivedOn: h.archived ? h.archivedOn ?? old?.archivedOn ?? today : null,
    );
  }

  Future<void> _update(_Data Function(_Data data) change, {bool isEdit = true}) {
    if (isEdit) _edits++;
    final run = _tail.then((_) async {
      final next = change(_data);
      final prefs = _prefs;
      if (prefs != null && !await prefs.setString(_key, jsonEncode(next))) {
        throw StateError('Could not write to device storage');
      }
      _data = next;
      _history = null;
    });
    _tail = run.then((_) {}, onError: (_) {});
    return run;
  }
}

/// One immutable version of the stored document.
class _Data {
  const _Data({
    this.name = '',
    this.reminder,
    this.habits = const [],
    this.logs = const {},
    this.journals = const {},
  });

  final String name;
  final String? reminder;
  final List<HabitRecord> habits;
  final HabitLogs logs;
  final Map<String, Journal> journals;

  _Data copyWith({
    String? name,
    String? Function()? reminder,
    List<HabitRecord>? habits,
    HabitLogs? logs,
    Map<String, Journal>? journals,
  }) =>
      _Data(
        name: name ?? this.name,
        reminder: reminder == null ? this.reminder : reminder(),
        habits: habits ?? this.habits,
        logs: logs ?? this.logs,
        journals: journals ?? this.journals,
      );

  HabitLogs logsWith(String day, String habitId, LogEntry? entry) {
    final values = {...?logs[day]};
    if (entry == null) {
      values.remove(habitId);
    } else {
      values[habitId] = entry;
    }
    final next = {...logs, day: values};
    if (values.isEmpty) next.remove(day);
    return next;
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'reminder': reminder,
        'habits': habits,
        'logs': logs,
        'journals': journals,
      };

  static _Data fromJson(Map<String, dynamic> j) => _Data(
        name: j['name'] as String? ?? '',
        reminder: j['reminder'] as String?,
        habits: [for (final h in j['habits'] as List? ?? const []) HabitRecord.fromJson((h as Map).cast())],
        logs: {
          for (final day in (j['logs'] as Map? ?? const {}).entries)
            day.key as String: {
              for (final e in (day.value as Map).entries) e.key as String: LogEntry.fromJson(e.value as List),
            },
        },
        journals: {
          for (final e in (j['journals'] as Map? ?? const {}).entries)
            e.key as String: Journal.fromJson((e.value as Map).cast()),
        },
      );
}

/// The data of someone using the app without an account, opened in main().
/// Null runs the app on sample data (demo mode and design tests).
final daybookStoreProvider = Provider<DaybookStore?>((ref) => null);

/// What the screens read: the signed-in account's copy, else [daybookStoreProvider].
final activeStoreProvider = Provider<DaybookStore?>((ref) {
  final device = ref.watch(daybookStoreProvider);
  final uid = ref.watch(authProvider.select((s) => s.isAuthenticated ? s.user!.uid : null));
  if (uid == null) return device;
  return device?.forAccount(uid) ?? DaybookStore.inMemory();
});

/// True when the user has no account and everything stays on this phone.
final isLocalProfileProvider = Provider<bool>(
  (ref) => ref.watch(daybookStoreProvider) != null && !ref.watch(authProvider.select((s) => s.isAuthenticated)),
);

/// Small device-wide values (cached quote, signed-in user). Null in tests.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);
