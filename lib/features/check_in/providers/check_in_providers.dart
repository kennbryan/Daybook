import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/daybook_store.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/draft_database.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/format.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/journal.dart';
import '../data/journal_repository.dart';

/// Today's saved check-in (null until saved).
class JournalController extends Notifier<Journal?> {
  @override
  Journal? build() => ref.watch(journalRepositoryProvider).find(dayKey(ref.watch(todayProvider)));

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

/// The open check-in. What the user picks is written to the draft database, so
/// closing the sheet or losing the app does not lose it.
class CheckInController extends Notifier<CheckInDraft> {
  DraftDatabase? _drafts;
  late String _draftKey;
  Timer? _autosave;
  var _edited = false;
  int? _startMood;

  @override
  CheckInDraft build() {
    final hasStore = ref.read(activeStoreProvider) != null;
    if (hasStore) {
      final day = dayKey(ref.read(todayProvider));
      final uid = ref.read(authProvider).user?.uid;
      _draftKey = uid == null ? day : '$uid/$day';
      _drafts = ref.read(draftDatabaseProvider);
      ref.onDispose(_flushDraft);
      _restoreDraft();
    }
    final saved = ref.read(todayJournalProvider);
    if (saved == null) return hasStore ? const CheckInDraft() : sampleCheckInDraft;
    return CheckInDraft(
      mood: saved.mood,
      energy: saved.energy,
      sleepHours: saved.sleepHours,
      tags: saved.tags,
      note: saved.note,
    );
  }

  Future<void> _restoreDraft() async {
    try {
      final d = await _drafts!.getDraft(_draftKey);
      if (d == null || !ref.mounted || _edited) return;
      state = CheckInDraft(
        mood: _startMood ?? d['mood'] as int?,
        energy: d['energy'] as int?,
        sleepHours: d['sleepHours'] as double,
        tags: d['tags'] as Set<String>,
        note: d['note'] as String,
      );
    } catch (_) {
      // No draft database on this platform: start from the saved check-in.
    }
  }

  void _edit(CheckInDraft next) {
    _edited = true;
    state = next;
    if (_drafts == null) return;
    _pending = next;
    _autosave?.cancel();
    _autosave = Timer(const Duration(milliseconds: 400), _flushDraft);
  }

  CheckInDraft? _pending;

  void _flushDraft() {
    _autosave?.cancel();
    final d = _pending;
    _pending = null;
    if (d == null) return;
    _drafts!
        .saveDraft(
          date: _draftKey,
          mood: d.mood,
          energy: d.energy,
          sleepHours: d.sleepHours,
          tags: d.tags,
          note: d.note,
        )
        .ignore();
  }

  Future<void> _discardDraft() async {
    _autosave?.cancel();
    _pending = null;
    try {
      await _drafts?.deleteDraft(_draftKey);
    } catch (_) {
      // A leftover draft must not turn a saved check-in into an error.
    }
  }

  /// The mood tapped on Today. The rest of an earlier draft is kept.
  void startWithMood(int m) {
    _startMood = m;
    state = state.copyWith(mood: m);
  }

  void setMood(int m) => _edit(state.copyWith(mood: m));
  void setEnergy(int e) => _edit(state.copyWith(energy: e));
  void setSleep(double h) => _edit(state.copyWith(sleepHours: h));
  void setNote(String n) => _edit(state.copyWith(note: n));

  void toggleTag(String tag) {
    final next = {...state.tags};
    if (!next.remove(tag)) next.add(tag);
    _edit(state.copyWith(tags: next));
  }

  /// Saves the check-in. Returns an error message, or null on success.
  Future<String?> save() async {
    final d = state;
    if (!d.canSave) return 'Pick a mood and energy first.';
    final journal = Journal(
      date: dayKey(ref.read(todayProvider)),
      mood: d.mood!,
      energy: d.energy!,
      sleepHours: d.sleepHours,
      tags: d.tags,
      note: d.note.trim(),
    );
    final today = ref.read(todayJournalProvider.notifier);
    state = d.copyWith(saving: true);
    try {
      await ref.read(journalRepositoryProvider).save(journal);
      await _discardDraft();
      today.set(journal);
      if (ref.mounted) state = state.copyWith(saving: false);
      return null;
    } catch (e) {
      if (ref.mounted) state = state.copyWith(saving: false);
      return e is ApiException ? e.message : "Couldn't save your check-in. Try again.";
    }
  }
}

final checkInProvider =
    NotifierProvider.autoDispose<CheckInController, CheckInDraft>(CheckInController.new);
