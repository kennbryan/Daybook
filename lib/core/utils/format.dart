import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Current time. Overridden in tests so screens render a fixed date.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class Fmt {
  Fmt._();

  /// "Monday, 26 October"
  static String longDay(DateTime d) => DateFormat('EEEE, d MMMM').format(d);

  /// "2026-10-26"
  static String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  /// "Oct 2026"
  static String monthYear(DateTime d) => DateFormat('MMM yyyy').format(d);

  static String greeting(DateTime now) {
    final h = now.hour;
    if (h < 11) return 'Good morning';
    if (h < 18) return 'Good afternoon';
    return 'Good evening';
  }

  /// ISO week number (1–53).
  static int isoWeek(DateTime d) {
    final thursday = d.add(Duration(days: 4 - d.weekday));
    final firstDay = DateTime(thursday.year, 1, 1);
    return 1 + thursday.difference(firstDay).inDays ~/ 7;
  }
}
