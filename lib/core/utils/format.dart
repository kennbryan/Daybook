import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'dates.dart';

/// Current time. Overridden in tests so screens render a fixed date.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The moment the screens show. Refreshed hourly and when the app resumes.
class NowController extends Notifier<DateTime> {
  @override
  DateTime build() => ref.watch(clockProvider)();

  void refresh() => state = ref.read(clockProvider)();
}

final nowProvider = NotifierProvider<NowController, DateTime>(NowController.new);

/// The current calendar day (midnight). Changes only when the date does.
final todayProvider = Provider<DateTime>((ref) => dateOnly(ref.watch(nowProvider)));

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
    final thursday = addDays(d, 4 - d.weekday);
    return 1 + daysBetween(DateTime(thursday.year), thursday) ~/ 7;
  }
}
