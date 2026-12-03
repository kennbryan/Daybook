class Journal {
  const Journal({
    required this.date,
    required this.mood,
    required this.energy,
    required this.sleepHours,
    this.tags = const {},
    this.note = '',
  });

  /// "YYYY-MM-DD"
  final String date;

  /// 1..5
  final int mood;

  /// 1..5
  final int energy;
  final double sleepHours;
  final Set<String> tags;
  final String note;

  Map<String, dynamic> toJson() => {
        'date': date,
        'mood': mood,
        'energy': energy,
        'sleepHours': sleepHours,
        'tags': tags.toList(),
        'note': note,
      };
}

/// Smart nudge returned with a saved check-in (spec §5.10).
class Nudge {
  const Nudge({required this.type, required this.message, this.habitId});

  final String type;
  final String message;
  final String? habitId;

  static Nudge? fromJson(Object? j) {
    if (j is! Map) return null;
    return Nudge(
      type: '${j['type']}',
      message: '${j['message']}',
      habitId: j['habitId'] as String?,
    );
  }
}

/// Tags offered on the check-in sheet: id → label.
const checkInTags = <String, String>{
  'work': 'Work',
  'study': 'Study',
  'social': 'Social',
  'family': 'Family',
  'outdoors': 'Outdoors',
  'sick': 'Sick',
  'travel': 'Travel',
  'rest': 'Rest',
};
