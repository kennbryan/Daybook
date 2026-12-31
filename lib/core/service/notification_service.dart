import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../utils/format.dart';

/// Schedules the daily check-in reminder.
abstract interface class ReminderService {
  /// Returns false when notifications are turned off for the app.
  Future<bool> scheduleDailyCheckIn({required int hour, required int minute});
  Future<void> cancelDailyCheckIn();
}

/// What the phone shows for a habit timer.
abstract interface class TimerAlerts {
  /// Shows the countdown and schedules the alert for [endsAt].
  Future<void> timerStarted({required String habit, required int minutes, required DateTime endsAt});
  Future<void> timerStopped();

  /// The app noticed the end itself. [late] is true when it was not running at that moment.
  Future<void> timerDone({required String habit, required int minutes, required bool late});

  /// False when Android may show the alert minutes late.
  Future<bool> canAlertOnTime();

  /// Opens the system setting for exact alarms and waits for the answer.
  Future<void> askToAlertOnTime();
}

class NotificationService implements ReminderService, TimerAlerts {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const _checkInId = 1001;
  static const _countdownId = 1002;
  static const _timerDoneId = 1003;

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    _initialized = true;
  }

  /// The next [hour]:[minute] on the phone's clock.
  static DateTime nextOccurrence(DateTime now, int hour, int minute) {
    final today = DateTime(now.year, now.month, now.day, hour, minute);
    return today.isAfter(now) ? today : DateTime(now.year, now.month, now.day + 1, hour, minute);
  }

  @override
  Future<bool> scheduleDailyCheckIn({required int hour, required int minute}) async {
    await init();
    final allowed = await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();

    await _plugin.zonedSchedule(
      id: _checkInId,
      title: 'Waktunya Check-in Harian',
      body: 'Luangkan 30 detik untuk mencatat mood, energi, dan tidurmu hari ini.',
      // The same moment expressed in UTC, so no time zone lookup is needed. The
      // app schedules again at every start, which follows time zone changes.
      scheduledDate: tz.TZDateTime.from(nextOccurrence(DateTime.now(), hour, minute), tz.UTC),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_check_in_channel',
          'Pengingat Check-in',
          channelDescription: 'Notifikasi pengingat check-in harian Daybook',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
    return allowed ?? true;
  }

  @override
  Future<void> cancelDailyCheckIn() async {
    await init();
    await _plugin.cancel(id: _checkInId);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Whether the alert on its way was scheduled to the second.
  bool _exact = false;

  static String _doneBody(String habit, int minutes) => '$habit: $minutes menit hari ini tercapai. Mantap!';

  static const _doneDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'habit_timer_done_channel',
      'Timer Selesai',
      channelDescription: 'Pemberitahuan saat timer habit selesai',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.alarm,
    ),
    iOS: DarwinNotificationDetails(),
  );

  @override
  Future<void> timerStarted({required String habit, required int minutes, required DateTime endsAt}) async {
    await init();
    try {
      await _android?.requestNotificationsPermission();
    } catch (_) {
      // Another permission question is open; the timer works without an answer.
    }
    _exact = await canAlertOnTime();
    await _plugin.cancel(id: _timerDoneId);
    final left = endsAt.difference(DateTime.now());
    if (left <= Duration.zero) return;
    await _plugin.zonedSchedule(
      id: _timerDoneId,
      title: 'Timer selesai',
      body: _doneBody(habit, minutes),
      scheduledDate: tz.TZDateTime.from(endsAt, tz.UTC),
      notificationDetails: _doneDetails,
      androidScheduleMode: _exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
    );
    // Android counts down by itself, so the app doesn't have to stay awake.
    if (_android == null) return;
    await _plugin.show(
      id: _countdownId,
      title: habit,
      body: 'Timer berjalan',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'habit_timer_channel',
          'Timer Habit',
          channelDescription: 'Hitung mundur timer habit yang sedang berjalan',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          autoCancel: false,
          onlyAlertOnce: true,
          when: endsAt.millisecondsSinceEpoch,
          usesChronometer: true,
          chronometerCountDown: true,
          timeoutAfter: left.inMilliseconds,
        ),
      ),
    );
  }

  @override
  Future<void> timerStopped() async {
    await init();
    await _plugin.cancel(id: _countdownId);
    await _plugin.cancel(id: _timerDoneId);
  }

  @override
  Future<void> timerDone({required String habit, required int minutes, required bool late}) async {
    await init();
    await _plugin.cancel(id: _countdownId);
    if (late) {
      // Seen in the app now. In the background the scheduled alert still counts.
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) await _plugin.cancel(id: _timerDoneId);
    } else if (!_exact) {
      await _plugin.cancel(id: _timerDoneId);
      await _plugin.show(
        id: _timerDoneId,
        title: 'Timer selesai',
        body: _doneBody(habit, minutes),
        notificationDetails: _doneDetails,
      );
    }
  }

  @override
  Future<bool> canAlertOnTime() async => await _android?.canScheduleExactNotifications() ?? true;

  @override
  Future<void> askToAlertOnTime() async => _android?.requestExactAlarmsPermission();
}

/// Set in main() on phones; null elsewhere and in tests.
final reminderServiceProvider = Provider<ReminderService?>((ref) => null);

/// Set in main() on phones; null elsewhere and in tests.
final timerAlertsProvider = Provider<TimerAlerts?>((ref) => null);

/// Checked again whenever the app comes back to the front.
final timerAlertsOnTimeProvider = FutureProvider.autoDispose<bool>((ref) async {
  ref.watch(nowProvider);
  return await ref.watch(timerAlertsProvider)?.canAlertOnTime() ?? true;
});

/// Keeps the phone's scheduled reminder equal to the profile setting.
class ReminderScheduler {
  ReminderScheduler(this._service);

  final ReminderService? _service;
  String? _time;
  Future<bool>? _run;

  /// Applies "HH:mm", or null for off. Repeating the current value does nothing.
  /// Returns false when the reminder can't be shown.
  Future<bool> apply(String? time) {
    final running = _run;
    if (running != null && time == _time) return running;
    _time = time;
    return _run = _apply(time, running);
  }

  Future<bool> _apply(String? time, Future<bool>? previous) async {
    await previous;
    final service = _service;
    if (service == null) return true;
    try {
      final parts = time?.split(':').map(int.tryParse).toList();
      if (parts == null || parts.length < 2 || parts[0] == null || parts[1] == null) {
        await service.cancelDailyCheckIn();
        return true;
      }
      return await service.scheduleDailyCheckIn(hour: parts[0]!, minute: parts[1]!);
    } catch (_) {
      return false;
    }
  }
}

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => ReminderScheduler(ref.watch(reminderServiceProvider)),
);
