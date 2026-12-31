/// A timer for a habit measured in minutes.
///
/// Only moments are stored, never a running count, so it stays right while the
/// app is in the background or closed.
class HabitTimer {
  const HabitTimer({
    required this.habitId,
    required this.day,
    required this.base,
    this.elapsed = Duration.zero,
    this.startedAt,
  });

  final String habitId;

  /// The day the minutes count for, also when the timer runs past midnight.
  final String day;

  /// Minutes of [day] that did not come from this timer.
  final int base;

  /// Time from before the last pause.
  final Duration elapsed;

  /// Null while paused.
  final DateTime? startedAt;

  bool get running => startedAt != null;

  Duration elapsedAt(DateTime now) {
    final since = startedAt == null ? Duration.zero : now.difference(startedAt!);
    // The phone's clock can be set back.
    return since.isNegative ? elapsed : elapsed + since;
  }

  /// Whole minutes of [day] so far, at most [target].
  int minutesAt(DateTime now, int target) => (base + elapsedAt(now).inMinutes).clamp(0, target);

  Duration leftAt(DateTime now, int target) {
    final left = Duration(minutes: target - base) - elapsedAt(now);
    return left.isNegative ? Duration.zero : left;
  }

  HabitTimer pausedAt(DateTime now) =>
      HabitTimer(habitId: habitId, day: day, base: base, elapsed: elapsedAt(now));

  HabitTimer resumedAt(DateTime now, {required int base}) =>
      HabitTimer(habitId: habitId, day: day, base: base, elapsed: elapsed, startedAt: now);

  HabitTimer withBase(int base) =>
      HabitTimer(habitId: habitId, day: day, base: base, elapsed: elapsed, startedAt: startedAt);

  Map<String, dynamic> toJson() => {
        'habitId': habitId,
        'day': day,
        'base': base,
        'elapsedMs': elapsed.inMilliseconds,
        'startedAt': startedAt?.millisecondsSinceEpoch,
      };

  factory HabitTimer.fromJson(Map<String, dynamic> j) => HabitTimer(
        habitId: j['habitId'] as String,
        day: j['day'] as String,
        base: j['base'] as int,
        elapsed: Duration(milliseconds: j['elapsedMs'] as int),
        startedAt: switch (j['startedAt']) {
          final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
          _ => null,
        },
      );
}

/// "12:34", or "1:02:03" from an hour up. Rounds up, so it reads 0:00 only at the end.
String formatCountdown(Duration left) {
  final s = (left.inMilliseconds / 1000).ceil();
  String two(int n) => n.toString().padLeft(2, '0');
  final clock = '${two(s ~/ 60 % 60)}:${two(s % 60)}';
  return s >= 3600 ? '${s ~/ 3600}:$clock' : clock;
}
