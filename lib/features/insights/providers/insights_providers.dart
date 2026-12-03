import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/insight.dart';

/// Weekly insight source. Uses local sample data.
abstract interface class InsightRepository {
  Future<WeeklyInsight> regenerate();
}

class DemoInsightRepository implements InsightRepository {
  @override
  Future<WeeklyInsight> regenerate() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    return sampleInsight;
  }
}

final insightRepositoryProvider = Provider<InsightRepository>((ref) => DemoInsightRepository());

class InsightsState {
  const InsightsState({required this.insight, this.loading = false});
  final WeeklyInsight insight;
  final bool loading;
}

class InsightsController extends Notifier<InsightsState> {
  @override
  InsightsState build() => const InsightsState(insight: sampleInsight);

  /// Returns an error message, or null on success.
  Future<String?> regenerate() async {
    if (state.loading) return null;
    state = InsightsState(insight: state.insight, loading: true);
    try {
      final next = await ref.read(insightRepositoryProvider).regenerate();
      if (ref.mounted) state = InsightsState(insight: next);
      return null;
    } catch (_) {
      if (ref.mounted) state = InsightsState(insight: state.insight);
      return 'Could not regenerate the insight.';
    }
  }
}

final insightsProvider = NotifierProvider<InsightsController, InsightsState>(InsightsController.new);
