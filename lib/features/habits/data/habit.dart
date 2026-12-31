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
        'weekdays' => HabitSchedule.weekdays(
            ((j['days'] as List?) ?? const [1, 2, 3, 4, 5]).map((d) => (d as num).toInt()).toList()..sort(),
          ),
        'timesPerWeek' || 'times_per_week' =>
          HabitSchedule.timesPerWeek(((j['timesPerWeek'] ?? j['times_per_week'] ?? 3) as num).toInt()),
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
    this.createdOn,
    this.archivedOn,
  });

  final String id;
  final String name;

  /// Icon key, see habitIcons.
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

  /// Set on habits from the server; the phone keeps them in HabitRecord.
  final DateTime? createdOn;
  final DateTime? archivedOn;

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
        createdOn: createdOn,
        archivedOn: archivedOn,
      );

  factory Habit.fromJson(Map<String, dynamic> j) {
    final type = switch ('${j['type'] ?? 'check'}'.toLowerCase()) {
      'count' => HabitType.count,
      'duration' || 'minutes' => HabitType.duration,
      _ => HabitType.check,
    };
    final unit = (j['unit'] as String?)?.trim();
    final reminder = ((j['reminderTime'] ?? j['reminder_time']) as String?)?.trim();
    final rawHistory = j['history'];
    final rawArchived = j['archived'] ?? j['is_archived'] ?? false;
    return Habit(
      id: '${j['id'] ?? j['habitId'] ?? j['habit_id'] ?? ''}',
      name: '${j['name'] ?? j['nama'] ?? ''}'.trim(),
      icon: '${j['icon'] ?? 'book'}',
      color: '${j['color'] ?? 'lavender'}',
      type: type,
      target: ((j['target'] as num?)?.toInt() ?? 1).clamp(1, 999),
      unit: unit != null && unit.isNotEmpty ? unit : null,
      schedule: j['schedule'] is Map
          ? HabitSchedule.fromJson((j['schedule'] as Map).cast<String, dynamic>())
          : const HabitSchedule.daily(),
      reminderTime: reminder != null && reminder.isNotEmpty ? reminder : null,
      streakBeforeToday: ((j['streakBeforeToday'] ?? j['streak_before_today'] ?? j['streak'] ?? 0) as num).toInt(),
      bestStreak: ((j['bestStreak'] ?? j['best_streak'] ?? 0) as num).toInt(),
      rate30: ((j['rate30'] ?? j['rate_30'] ?? 0) as num).toDouble().clamp(0.0, 1.0),
      history: rawHistory is List
          ? [for (final v in rawHistory) v == null ? null : (v is bool ? v : v == 1 || v == 'true')]
          : const [null, null, null, null, null, null],
      archived: rawArchived is bool ? rawArchived : rawArchived == 1 || rawArchived == 'true',
      createdOn: DateTime.tryParse('${j['createdOn']}'),
      archivedOn: DateTime.tryParse('${j['archivedOn']}'),
    );
  }
  Habit withId(String id) => Habit(
        id: id,
        name: name,
        icon: icon,
        color: color,
        type: type,
        target: target,
        unit: unit,
        schedule: schedule,
        reminderTime: reminderTime,
        history: history,
      );

  Habit withStats({
    required int streakBeforeToday,
    required int bestStreak,
    required double rate30,
    required List<bool?> history,
  }) =>
      Habit(
        id: id,
        name: name,
        icon: icon,
        color: color,
        type: type,
        target: target,
        unit: unit,
        schedule: schedule,
        reminderTime: reminderTime,
        streakBeforeToday: streakBeforeToday,
        bestStreak: bestStreak,
        rate30: rate30,
        history: history,
        archived: archived,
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
