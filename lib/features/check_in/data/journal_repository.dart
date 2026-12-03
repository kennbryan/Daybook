import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'journal.dart';

/// Where daily check-ins are stored.
abstract interface class JournalRepository {
  /// Creates the entry, or updates it when [exists]. Returns a nudge, if any.
  Future<Nudge?> save(Journal journal, {required bool exists});
}

/// Local implementation: the nudge is computed in CheckInController.
class DemoJournalRepository implements JournalRepository {
  @override
  Future<Nudge?> save(Journal journal, {required bool exists}) async => null;
}

final journalRepositoryProvider = Provider<JournalRepository>((ref) => DemoJournalRepository());
