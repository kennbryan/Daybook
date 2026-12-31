import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/daybook_store.dart';
import '../../../core/utils/format.dart';
import '../../check_in/providers/check_in_providers.dart';
import '../../habits/providers/habits_providers.dart';
import '../data/insight.dart';
import '../data/insight_builder.dart';

/// Weekly insight source.
abstract interface class InsightRepository {
  WeeklyInsight current(DateTime now);
  Future<WeeklyInsight> regenerate(DateTime now);
}

/// Computes the insight from the logs and check-ins on the device.
class LocalInsightRepository implements InsightRepository {
  LocalInsightRepository(this._store);

  final DaybookStore _store;

  @override
  WeeklyInsight current(DateTime now) =>
      buildInsight(history: _store.history(now), journals: _store.journals, now: now);

  @override
  Future<WeeklyInsight> regenerate(DateTime now) async => current(now);
}

/// Sample insight for demo mode and design tests.
class DemoInsightRepository implements InsightRepository {
  @override
  WeeklyInsight current(DateTime now) => sampleInsight;

  @override
  Future<WeeklyInsight> regenerate(DateTime now) async {
    await Future<void>.delayed(const Duration(seconds: 1));
    return sampleInsight;
  }
}

final insightRepositoryProvider = Provider<InsightRepository>((ref) {
  final store = ref.watch(activeStoreProvider);
  return store == null ? DemoInsightRepository() : LocalInsightRepository(store);
});

class InsightsState {
  const InsightsState({required this.insight, this.loading = false});
  final WeeklyInsight insight;
  final bool loading;
}

class InsightsController extends Notifier<InsightsState> {
  @override
  InsightsState build() {
    // Recompute whenever a habit, log, check-in or the day changes.
    ref
      ..watch(habitsProvider)
      ..watch(todayJournalProvider)
      ..watch(todayProvider);
    return InsightsState(insight: ref.watch(insightRepositoryProvider).current(ref.read(clockProvider)()));
  }

  /// Returns an error message, or null on success.
  Future<String?> regenerate() async {
    if (state.loading) return null;
    state = InsightsState(insight: state.insight, loading: true);
    try {
      final next = await ref.read(insightRepositoryProvider).regenerate(ref.read(clockProvider)());
      if (ref.mounted) state = InsightsState(insight: next);
      return null;
    } catch (_) {
      if (ref.mounted) state = InsightsState(insight: state.insight);
      return 'Could not regenerate the insight.';
    }
  }
}

final insightsProvider = NotifierProvider<InsightsController, InsightsState>(InsightsController.new);

/// The habit that goes with the user's better days, for the check-in nudge.
class MoodBooster {
  const MoodBooster({required this.habitId, required this.message});
  final String habitId;
  final String message;
}

final moodBoosterProvider = Provider<MoodBooster?>((ref) {
  if (ref.watch(activeStoreProvider) == null) {
    return const MoodBooster(
      habitId: 'h_walk',
      message: 'Rough day? A walk usually lifts your mood by about 0.9. Even 10 minutes counts.',
    );
  }
  final top = ref.watch(insightsProvider).insight.moodByHabit.firstOrNull;
  final id = top?.habitId;
  if (top == null || id == null || top.diff < notableMoodDiff) return null;
  return MoodBooster(
    habitId: id,
    message: 'Rough day? Your mood is about ${top.diff.toStringAsFixed(1)} higher on days you do “${top.label}”.',
  );
});

/// Shown when the picked mood is low and the booster habit is due but not done.
final moodNudgeProvider = Provider.autoDispose<MoodBooster?>((ref) {
  final mood = ref.watch(checkInProvider.select((d) => d.mood));
  if (mood == null || mood > 2) return null;
  final booster = ref.watch(moodBoosterProvider);
  final habit = ref.watch(activeHabitsProvider).where((h) => h.id == booster?.habitId).firstOrNull;
  if (habit == null || !habit.schedule.isScheduledOn(ref.watch(todayProvider))) return null;
  return (ref.watch(todayLogsProvider)[habit.id] ?? 0) < habit.target ? booster : null;
});
