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

  bool sameAs(Journal other) =>
      date == other.date &&
      mood == other.mood &&
      energy == other.energy &&
      sleepHours == other.sleepHours &&
      note == other.note &&
      tags.length == other.tags.length &&
      tags.containsAll(other.tags);

  static Journal fromJson(Map<String, dynamic> j) => Journal(
        date: j['date'] as String,
        mood: j['mood'] as int,
        energy: j['energy'] as int,
        sleepHours: (j['sleepHours'] as num).toDouble(),
        tags: {for (final t in j['tags'] as List) t as String},
        note: j['note'] as String,
      );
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
