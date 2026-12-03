import '../../../core/widgets/heatmap.dart';
import 'habit.dart';

/// Sample data matching the design canvas (Raka, Monday 26 October).
class HabitsSampleData {
  HabitsSampleData._();

  static const habits = <Habit>[
    Habit(
      id: 'h_read',
      name: 'Read 20 pages',
      icon: 'book',
      color: 'lavender',
      streakBeforeToday: 11,
      bestStreak: 21,
      rate30: 0.93,
      history: [true, true, true, true, true, true],
    ),
    Habit(
      id: 'h_water',
      name: 'Drink water',
      icon: 'droplet',
      color: 'sky',
      type: HabitType.count,
      target: 8,
      unit: 'glasses',
      reminderTime: '09:00',
      streakBeforeToday: 4,
      bestStreak: 9,
      rate30: 0.7,
      history: [false, false, true, true, true, true],
    ),
    Habit(
      id: 'h_walk',
      name: '10-min walk',
      icon: 'walk',
      color: 'mint',
      streakBeforeToday: 6,
      bestStreak: 14,
      rate30: 0.8,
      history: [true, true, true, true, true, true],
    ),
    Habit(
      id: 'h_phone',
      name: 'No phone after 22:00',
      icon: 'phone-off',
      color: 'rose',
      reminderTime: '21:45',
      streakBeforeToday: 3,
      bestStreak: 8,
      rate30: 0.63,
      history: [true, false, false, true, true, true],
    ),
    Habit(
      id: 'h_stretch',
      name: 'Stretch 5 min',
      icon: 'leaf',
      color: 'peach',
      streakBeforeToday: 8,
      bestStreak: 12,
      rate30: 0.9,
      history: [true, true, true, true, true, true],
    ),
  ];

  /// Today's log values (habitId → value).
  static const todayValues = <String, int>{
    'h_read': 1,
    'h_water': 5,
    'h_walk': 0,
    'h_phone': 0,
    'h_stretch': 1,
  };

  /// Completion ratios for the 6 days before today (Tue 20 → Sun 25).
  static const pastWeekRatios = <double>[1, 0.8, 1, 0.6, 0.4, 1];

  /// Overview tiles on the Habits screen.
  static const rate30 = 0.86;
  static const perfectDays = 9;
  static const bestStreak = 21;

  /// 11 full weeks before this one, deterministic (Saturdays weaker), like the
  /// design script. Returns 77 levels, column-major.
  static List<int> pastHeatLevels() {
    var seed = 7;
    double rand() {
      seed = (seed * 9301 + 49297) % 233280;
      return seed / 233280;
    }

    final levels = <int>[];
    for (var w = 0; w < 11; w++) {
      for (var d = 0; d < 7; d++) {
        var r = rand() + w * 0.035;
        if (d == 5) r -= 0.35;
        levels.add(r < 0.25 ? 0 : r < 0.55 ? 1 : r < 0.85 ? 2 : 3);
      }
    }
    return levels;
  }

  /// Full 12-week grid where today is Monday of the last column.
  static List<HeatCell> heatCells(double todayRatio) => [
        for (final l in pastHeatLevels()) HeatCell(level: l),
        HeatCell.today(heatLevelFor(todayRatio)),
        for (var i = 0; i < 6; i++) const HeatCell.future(),
      ];

  /// Same thresholds as the design script.
  static int heatLevelFor(double r) => r < 0.25 ? 0 : r < 0.55 ? 1 : r < 0.85 ? 2 : 3;
}
