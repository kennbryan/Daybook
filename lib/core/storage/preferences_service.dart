import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PreferencesService {
  static const _keyReminderEnabled = 'daily_reminder_enabled';
  static const _keyReminderHour = 'daily_reminder_hour';
  static const _keyReminderMinute = 'daily_reminder_minute';
  static const _keyFirestoreSyncEnabled = 'firestore_sync_enabled';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<bool> isReminderEnabled() async {
    final prefs = await _prefs;
    return prefs.getBool(_keyReminderEnabled) ?? false;
  }

  Future<void> setReminderEnabled(bool value) async {
    final prefs = await _prefs;
    await prefs.setBool(_keyReminderEnabled, value);
  }

  Future<({int hour, int minute})> getReminderTime() async {
    final prefs = await _prefs;
    return (
      hour: prefs.getInt(_keyReminderHour) ?? 20,
      minute: prefs.getInt(_keyReminderMinute) ?? 0,
    );
  }

  Future<void> setReminderTime(int hour, int minute) async {
    final prefs = await _prefs;
    await prefs.setInt(_keyReminderHour, hour);
    await prefs.setInt(_keyReminderMinute, minute);
  }

  Future<bool> isFirestoreSyncEnabled() async {
    final prefs = await _prefs;
    return prefs.getBool(_keyFirestoreSyncEnabled) ?? true;
  }

  Future<void> setFirestoreSyncEnabled(bool value) async {
    final prefs = await _prefs;
    await prefs.setBool(_keyFirestoreSyncEnabled, value);
  }
}

final preferencesServiceProvider = Provider<PreferencesService>((ref) {
  return PreferencesService();
});