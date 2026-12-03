import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_icon.dart';
import '../data/habit.dart';

extension HabitVisuals on Habit {
  HabitPalette get palette => HabitPalette.forKey(color);
  String get iconSvg => AppIcons.forKey(icon);
}
