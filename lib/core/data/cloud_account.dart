import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/check_in/data/journal.dart';
import '../../features/habits/data/habit_history.dart';
import '../../features/profile/data/profile_repository.dart';

/// What the cloud sent: every habit, plus the days and check-ins that changed.
class CloudChanges {
  const CloudChanges({required this.habits, required this.days, required this.journals, this.cursor});

  final List<HabitRecord> habits;

  /// Day key → habit id → entry. Each day is complete, so it replaces the day here.
  final HabitLogs days;
  final List<Journal> journals;

  /// Pass to the next [CloudAccount.fetch] to only receive later changes.
  final int? cursor;
}

/// Accounts and their data in Firebase, without a server of our own.
///
/// The `save` and `delete` methods for data return at once: Firebase keeps the
/// change on the phone and sends it when there is internet.
abstract interface class CloudAccount implements AuthRepository, ProfileRepository {
  /// Starts Firebase ahead of time, so signing in does not have to wait for it.
  void prepare();

  /// Asks the server. Changes still waiting on this phone are included. Throws when offline.
  Future<CloudChanges> fetch(String uid, {int? cursor});

  void saveHabit(String uid, HabitRecord record);

  /// Removes the habit and its entries on [days].
  void deleteHabit(String uid, String habitId, List<String> days);

  /// Null removes the entry.
  void saveLog(String uid, String day, String habitId, LogEntry? entry);
  void saveJournal(String uid, Journal journal);

  /// Adds data entered before there was an account. Returns when it is stored online.
  Future<void> import(
    String uid, {
    required List<HabitRecord> habits,
    required HabitLogs logs,
    required Iterable<Journal> journals,
  });
}

/// Set in main() when accounts live in Firebase. Null means accounts use the
/// REST server at API_URL.
final cloudAccountProvider = Provider<CloudAccount?>((ref) => null);
