import '../../../core/theme/app_theme.dart';
import '../data/habit.dart';
import '../data/habit_icons.dart';

extension HabitVisuals on Habit {
  HabitPalette get palette => HabitPalette.forKey(color);
  String get iconSvg => habitIconSvg(icon);
}
