import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/format.dart';
import '../../habits/providers/habits_providers.dart';
import '../data/journal.dart';
import '../data/journal_repository.dart';

/// Today's saved check-in (null until saved).
class JournalController extends Notifier<Journal?> {
  @override
  Journal? build() => null;

  void set(Journal j) => state = j;
}

final todayJournalProvider = NotifierProvider<JournalController, Journal?>(JournalController.new);

class CheckInDraft {
  const CheckInDraft({
    this.mood,
    this.energy,
    this.sleepHours = 7,
    this.tags = const {},
    this.note = '',
    this.saving = false,
  });

  final int? mood;
  final int? energy;
  final double sleepHours;
  final Set<String> tags;
  final String note;
  final bool saving;

  bool get canSave => mood != null && energy != null && !saving;

  CheckInDraft copyWith({
    int? mood,
    int? energy,
    double? sleepHours,
    Set<String>? tags,
    String? note,
    bool? saving,
  }) =>
      CheckInDraft(
        mood: mood ?? this.mood,
        energy: energy ?? this.energy,
        sleepHours: sleepHours ?? this.sleepHours,
        tags: tags ?? this.tags,
        note: note ?? this.note,
        saving: saving ?? this.saving,
      );
}

/// Sample selection from the design (mood Bad, energy 2, 5.5 h, Study).
const sampleCheckInDraft = CheckInDraft(mood: 2, energy: 2, sleepHours: 5.5, tags: {'study'});

/// The user's "mood booster" habit (largest mood difference), from insights.
/// Used for the local nudge in demo mode.
const moodBoosterHabitId = 'h_walk';
const moodBoosterDiff = 0.9;

class CheckInController extends Notifier<CheckInDraft> {
  @override
  CheckInDraft build() {
    final saved = ref.read(todayJournalProvider);
    if (saved == null) return sampleCheckInDraft;
    return CheckInDraft(
      mood: saved.mood,
      energy: saved.energy,
      sleepHours: saved.sleepHours,
      tags: saved.tags,
      note: saved.note,
    );
  }

  void setMood(int m) => state = state.copyWith(mood: m);
  void setEnergy(int e) => state = state.copyWith(energy: e);
  void setSleep(double h) => state = state.copyWith(sleepHours: h);
  void setNote(String n) => state = state.copyWith(note: n);

  void toggleTag(String tag) {
    final next = {...state.tags};
    if (!next.remove(tag)) next.add(tag);
    state = state.copyWith(tags: next);
  }

  /// Saves the check-in. Returns an error message, or null on success.
  Future<String?> save() async {
    final d = state;
    if (!d.canSave) return 'Pick a mood and energy first.';
    final journal = Journal(
      date: Fmt.isoDate(ref.read(clockProvider)()),
      mood: d.mood!,
      energy: d.energy!,
      sleepHours: d.sleepHours,
      tags: d.tags,
      note: d.note.trim(),
    );
    state = d.copyWith(saving: true);
    try {
      final exists = ref.read(todayJournalProvider) != null;
      await ref.read(journalRepositoryProvider).save(journal, exists: exists);
      ref.read(todayJournalProvider.notifier).set(journal);
      if (ref.mounted) state = state.copyWith(saving: false);
      return null;
    } catch (_) {
      if (ref.mounted) state = state.copyWith(saving: false);
      return "Couldn't save your check-in. Check your connection.";
    }
  }
}

final checkInProvider =
    NotifierProvider.autoDispose<CheckInController, CheckInDraft>(CheckInController.new);

/// Local version of the "mood booster" rule (spec §5.10): mood ≤ 2 and the
/// booster habit isn't done today.
final moodNudgeVisibleProvider = Provider.autoDispose<bool>((ref) {
  final mood = ref.watch(checkInProvider.select((d) => d.mood));
  if (mood == null || mood > 2) return false;
  final logs = ref.watch(todayLogsProvider);
  final booster = ref.watch(habitsProvider).where((h) => h.id == moodBoosterHabitId).firstOrNull;
  if (booster == null) return true;
  return (logs[booster.id] ?? 0) < booster.target;
});
