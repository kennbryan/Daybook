enum HabitType { check, count, duration }

enum ScheduleKind { daily, weekdays, timesPerWeek }

class HabitSchedule {
  const HabitSchedule.daily()
      : kind = ScheduleKind.daily,
        days = const [],
        timesPerWeek = null;
  const HabitSchedule.weekdays(this.days)
      : kind = ScheduleKind.weekdays,
        timesPerWeek = null;
  const HabitSchedule.timesPerWeek(int this.timesPerWeek)
      : kind = ScheduleKind.timesPerWeek,
        days = const [];

  final ScheduleKind kind;

  /// 1 = Mon … 7 = Sun
  final List<int> days;
  final int? timesPerWeek;

  bool isScheduledOn(DateTime d) => kind != ScheduleKind.weekdays || days.contains(d.weekday);

  static const _short = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  String get label => switch (kind) {
        ScheduleKind.daily => 'Daily',
        ScheduleKind.weekdays => days.map((d) => _short[d - 1]).join(', '),
        ScheduleKind.timesPerWeek => '$timesPerWeek× a week',
      };

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        if (kind == ScheduleKind.weekdays) 'days': days,
        if (kind == ScheduleKind.timesPerWeek) 'timesPerWeek': timesPerWeek,
      };

  static HabitSchedule fromJson(Map<String, dynamic> j) => switch (j['kind']) {
        'weekdays' => HabitSchedule.weekdays(List<int>.from(j['days'] as List)),
        'timesPerWeek' => HabitSchedule.timesPerWeek(j['timesPerWeek'] as int),
        _ => const HabitSchedule.daily(),
      };
}

class Habit {
  const Habit({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.type = HabitType.check,
    this.target = 1,
    this.unit,
    this.schedule = const HabitSchedule.daily(),
    this.reminderTime,
    this.streakBeforeToday = 0,
    this.bestStreak = 0,
    this.rate30 = 0,
    this.history = const [],
    this.archived = false,
  });

  final String id;
  final String name;

  /// Icon key, see AppIcons.byKey.
  final String icon;

  /// Palette name or hex, see HabitPalette.forKey.
  final String color;
  final HabitType type;
  final int target;
  final String? unit;
  final HabitSchedule schedule;
  final String? reminderTime;

  /// Streak through yesterday; today's completion adds one.
  final int streakBeforeToday;
  final int bestStreak;
  final double rate30;

  /// Completion of the 6 days before today, oldest first (null = not scheduled / before start).
  final List<bool?> history;
  final bool archived;

  bool get isCount => type != HabitType.check;

  /// Text shown under the name on the Habits list ("Daily", "8 glasses").
  String get scheduleText =>
      type == HabitType.check ? schedule.label : '$target ${unit ?? ''}'.trim();

  int streakWith({required bool doneToday}) => streakBeforeToday + (doneToday ? 1 : 0);

  Habit copyWith({
    String? name,
    String? icon,
    String? color,
    HabitType? type,
    int? target,
    String? unit,
    HabitSchedule? schedule,
    bool? archived,
  }) =>
      Habit(
        id: id,
        name: name ?? this.name,
        icon: icon ?? this.icon,
        color: color ?? this.color,
        type: type ?? this.type,
        target: target ?? this.target,
        unit: unit ?? this.unit,
        schedule: schedule ?? this.schedule,
        reminderTime: reminderTime,
        streakBeforeToday: streakBeforeToday,
        bestStreak: bestStreak,
        rate30: rate30,
        history: history,
        archived: archived ?? this.archived,
      );

  /// JSON form of the habit.
  Map<String, dynamic> toJson() => {
        'name': name,
        'icon': icon,
        'color': color,
        'type': type.name,
        'target': target,
        'unit': unit,
        'schedule': schedule.toJson(),
        'reminderTime': reminderTime,
      };

}
