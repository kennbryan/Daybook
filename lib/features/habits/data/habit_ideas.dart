import 'habit.dart';

/// Ready-made habits that fill in the form, ready to be changed.
const habitIdeas = <Habit>[
  Habit(id: '', name: 'Drink water', icon: 'droplet', color: 'sky', type: HabitType.count, target: 8, unit: 'glasses'),
  Habit(id: '', name: 'Go for a walk', icon: 'walk', color: 'mint', type: HabitType.duration, target: 30, unit: 'min'),
  Habit(id: '', name: 'Read a book', icon: 'book', color: 'lavender', type: HabitType.count, target: 20, unit: 'pages'),
  Habit(id: '', name: 'Study', icon: 'graduation-cap', color: 'lemon', type: HabitType.duration, target: 45, unit: 'min'),
  Habit(id: '', name: 'Work out', icon: 'dumbbell', color: 'peach', schedule: HabitSchedule.timesPerWeek(3)),
  Habit(id: '', name: 'Sleep before 23:00', icon: 'moon', color: 'violet'),
  Habit(id: '', name: 'Take a calm break', icon: 'flower-2', color: 'teal', type: HabitType.duration, target: 10, unit: 'min'),
  Habit(id: '', name: 'Eat fruit', icon: 'apple', color: 'rose', type: HabitType.count, target: 2, unit: 'pieces'),
  Habit(id: '', name: 'Tidy my room', icon: 'broom', color: 'lime', schedule: HabitSchedule.weekdays([6, 7])),
  Habit(id: '', name: 'Save money', icon: 'piggy-bank', color: 'mint'),
  Habit(id: '', name: 'Learn a language', icon: 'languages', color: 'sky', type: HabitType.duration, target: 15, unit: 'min'),
  Habit(id: '', name: 'No sugary drinks', icon: 'candy-off', color: 'slate'),
];
