class InsightCard {
  const InsightCard({
    required this.type,
    required this.title,
    required this.body,
    required this.metric,
    this.habit,
  });

  /// mood | sleep | energy | keystone | weekday | streak | struggle | trend
  final String type;
  final String title;
  final String body;
  final String metric;
  final String? habit;

  static InsightCard fromJson(Map<String, dynamic> j) => InsightCard(
        type: '${j['type']}',
        title: '${j['title']}',
        body: '${j['body']}',
        metric: '${j['metric'] ?? ''}',
        habit: j['habit'] as String? ?? j['habitId'] as String?,
      );
}

class MoodByHabit {
  const MoodByHabit({required this.label, required this.done, required this.missed, this.habitId});

  /// Chart label, e.g. "Took a 10-min walk".
  final String label;
  final double done;
  final double missed;
  final String? habitId;

  double get diff => done - missed;

  static MoodByHabit fromJson(Map<String, dynamic> j) => MoodByHabit(
        label: '${j['habit']}',
        done: (j['done'] as num).toDouble(),
        missed: (j['missed'] as num).toDouble(),
        habitId: j['habitId'] as String?,
      );
}

class WeeklyInsight {
  const WeeklyInsight({
    required this.weekId,
    required this.headline,
    required this.cards,
    required this.tip,
    required this.moodByHabit,
    required this.checkInDays,
    required this.updatedLabel,
    this.source = 'ai',
  });

  /// "2026-W44"
  final String weekId;
  final String headline;
  final List<InsightCard> cards;
  final String tip;
  final List<MoodByHabit> moodByHabit;
  final int checkInDays;
  final String updatedLabel;

  /// ai | template | insufficient_data (the app computes the last two itself)
  final String source;

  int get weekNumber => int.tryParse(weekId.split('W').last) ?? 0;

  /// Parses an insight from JSON.
  static WeeklyInsight fromJson(Map<String, dynamic> j) {
    final stats = (j['stats'] as Map?)?.cast<String, dynamic>() ?? const {};
    return WeeklyInsight(
      weekId: '${j['weekId']}',
      headline: '${j['headline']}',
      cards: [
        for (final c in (j['cards'] as List? ?? const [])) InsightCard.fromJson((c as Map).cast()),
      ],
      tip: '${j['tip'] ?? ''}',
      moodByHabit: [
        for (final m in (stats['moodByHabit'] as List? ?? const []))
          MoodByHabit.fromJson((m as Map).cast()),
      ],
      checkInDays: (stats['checkInDays'] as num?)?.toInt() ?? 0,
      updatedLabel: 'updated ${j['createdAtLabel'] ?? 'Mon 07:00'}',
      source: '${j['source'] ?? 'ai'}',
    );
  }
}

/// Sample insight from the design (week 44).
const sampleInsight = WeeklyInsight(
  weekId: '2026-W44',
  headline: 'Walking is your mood lever. Your best days start with a short walk.',
  checkInDays: 24,
  updatedLabel: 'updated Mon 07:00',
  moodByHabit: [
    MoodByHabit(label: 'Took a 10-min walk', done: 4.1, missed: 3.2, habitId: 'h_walk'),
    MoodByHabit(label: 'Skipped the phone after 22:00', done: 3.9, missed: 3.3, habitId: 'h_phone'),
    MoodByHabit(label: 'Read 20 pages', done: 3.8, missed: 3.5, habitId: 'h_read'),
    MoodByHabit(label: 'Stretched 5 min', done: 3.7, missed: 3.6, habitId: 'h_stretch'),
  ],
  cards: [
    InsightCard(
      type: 'sleep',
      metric: '+38 min',
      title: 'More sleep, no phone',
      body: 'You sleep longer after nights without your phone past 22:00.',
      habit: 'h_phone',
    ),
    InsightCard(
      type: 'keystone',
      metric: '93%',
      title: 'Reading sticks',
      body: 'You read on almost every day you also took a walk.',
      habit: 'h_read',
    ),
  ],
  tip: 'Saturday is your toughest day. Plan a walk with a friend for this weekend.',
);
