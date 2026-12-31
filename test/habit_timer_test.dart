@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tubespab/core/data/daybook_store.dart';
import 'package:tubespab/core/router/app_router.dart';
import 'package:tubespab/core/router/routes.dart';
import 'package:tubespab/core/service/notification_service.dart';
import 'package:tubespab/core/utils/dates.dart';
import 'package:tubespab/core/utils/format.dart';
import 'package:tubespab/features/habits/data/habit.dart';
import 'package:tubespab/features/habits/data/habit_timer.dart';
import 'package:tubespab/features/habits/providers/habit_timer_provider.dart';
import 'package:tubespab/features/habits/providers/habits_providers.dart';

import 'helpers.dart';

class _Alerts implements TimerAlerts {
  final calls = <String>[];
  bool exact = true;

  @override
  Future<void> timerStarted({required String habit, required int minutes, required DateTime endsAt}) async =>
      calls.add('$habit rings ${endsAt.hour}:${'${endsAt.minute}'.padLeft(2, '0')}');
  @override
  Future<void> timerStopped() async => calls.add('stopped');
  @override
  Future<void> timerDone({required String habit, required int minutes, required bool late}) async =>
      calls.add('$habit done${late ? ' late' : ''}');
  @override
  Future<bool> canAlertOnTime() async => exact;
  @override
  Future<void> askToAlertOnTime() async => exact = true;
}

const _read = Habit(
    id: '', name: 'Read', icon: 'book', color: 'lavender', type: HabitType.duration, target: 20, unit: 'min');
const _walk =
    Habit(id: '', name: 'Walk', icon: 'walk', color: 'mint', type: HabitType.duration, target: 30, unit: 'min');

void main() {
  late DateTime now;
  late _Alerts alerts;
  late DaybookStore store;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = designNow;
    alerts = _Alerts();
  });

  Future<ProviderContainer> launch(WidgetTester tester, {Size size = const Size(390, 844)}) => pumpDaybook(
        tester,
        size: size,
        clock: () => now,
        overrides: [
          daybookStoreProvider.overrideWithValue(store),
          timerAlertsProvider.overrideWithValue(alerts),
        ],
      );

  /// Starts the app with "Read" (20 min) and "Walk" (30 min).
  Future<ProviderContainer> withHabits(WidgetTester tester, {Size size = const Size(390, 844)}) async {
    // Opened here, not in setUp: its futures must belong to the test's clock.
    store = await DaybookStore.open();
    final c = await launch(tester, size: size);
    await c.read(habitsProvider.notifier).create(_read);
    now = now.add(const Duration(milliseconds: 1));
    await c.read(habitsProvider.notifier).create(_walk);
    await settle(tester);
    alerts.calls.clear();
    return c;
  }

  Future<void> pass(WidgetTester tester, Duration time) async {
    now = now.add(time);
    await tester.pump(time);
    await settle(tester);
  }

  Habit habit(ProviderContainer c, String name) => c.read(habitsProvider).singleWhere((h) => h.name == name);
  int? saved(ProviderContainer c, String name, [DateTime? day]) =>
      store.logs[dayKey(day ?? designNow)]?[habit(c, name).id]?.value;

  test('countdown text', () {
    expect(formatCountdown(const Duration(minutes: 20)), '20:00');
    expect(formatCountdown(const Duration(seconds: 59, milliseconds: 1)), '01:00');
    expect(formatCountdown(const Duration(milliseconds: 1)), '00:01');
    expect(formatCountdown(Duration.zero), '00:00');
    expect(formatCountdown(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
  });

  testWidgets('one tap starts, the sheet counts down, pause saves the minutes', (tester) async {
    final c = await withHabits(tester);
    expect(find.text('0/20 min'), findsOneWidget);
    await tapLabel(tester, 'Start timer: Read');
    expect(find.text('20:00'), findsWidgets);
    expect(alerts.calls.last, 'Read rings 20:50');

    await pass(tester, const Duration(minutes: 8, seconds: 15));
    expect(find.text('11:45'), findsWidgets);
    expect(find.text('8 of 20 min today'), findsOneWidget);
    await tester.tap(find.text('Pause'));
    await settle(tester);
    expect(saved(c, 'Read'), 8);
    expect(alerts.calls.last, 'stopped');

    // Time does not count while paused, and the seconds are kept.
    await pass(tester, const Duration(minutes: 3));
    expect(find.text('11:45'), findsOneWidget);
    await tester.tap(find.text('Resume'));
    await settle(tester);
    await pass(tester, const Duration(minutes: 11, seconds: 45));
    expect(saved(c, 'Read'), 20);
    expect(find.text('20 min today. Nice work!'), findsOneWidget);
    expect(alerts.calls.last, 'Read done');
    expect(c.read(habitTimerProvider), isNull);
    expect(store.timer, isNull);

    await tester.tap(find.text('Close'));
    await settle(tester);
    expect(find.text('1 of 2 done'), findsOneWidget);
    // A tap on the finished habit must not wipe the minutes.
    await tapLabel(tester, 'Read is done. Open timer');
    expect(saved(c, 'Read'), 20);
    await tester.tap(find.text('Start over'));
    await settle(tester);
    expect(saved(c, 'Read'), isNull);
    expect(find.text('20:00'), findsOneWidget);
  });

  testWidgets('the row pauses and resumes without opening the sheet', (tester) async {
    final c = await withHabits(tester);
    await tapLabel(tester, 'Start timer: Read');
    Navigator.of(tester.element(find.text('Pause'))).pop();
    await settle(tester);
    await pass(tester, const Duration(minutes: 5));
    expect(find.text('15:00'), findsOneWidget);
    await tapLabel(tester, 'Pause timer: Read');
    expect(find.text('5/20 min'), findsOneWidget);
    expect(saved(c, 'Read'), 5);
    await tapLabel(tester, 'Resume timer: Read');
    expect(find.text('Pause'), findsNothing);
    expect(find.text('15:00'), findsOneWidget);
    await c.read(habitTimerProvider.notifier).pause();
  });

  testWidgets('minutes can be added by hand, with and without a running timer', (tester) async {
    final c = await withHabits(tester);
    await tapLabel(tester, 'Read: 0 of 20 minutes. Open timer');
    await tester.tap(find.text('+5 min'));
    await settle(tester);
    expect(saved(c, 'Read'), 5);
    expect(find.text('15:00'), findsOneWidget);
    await tester.tap(find.text('Start'));
    await settle(tester);
    await pass(tester, const Duration(minutes: 2, seconds: 30));
    await tester.tap(find.text('+5 min'));
    await settle(tester);
    expect(find.text('07:30'), findsWidgets);
    expect(saved(c, 'Read'), 12);
    await tester.tap(find.text('−5 min'));
    await settle(tester);
    expect(find.text('12:30'), findsWidgets);
    await tester.tap(find.text('All done'));
    await settle(tester);
    expect(saved(c, 'Read'), 20);
    expect(c.read(habitTimerProvider), isNull);
    expect(alerts.calls.last, 'stopped');
  });

  testWidgets('starting another timer saves the first', (tester) async {
    final c = await withHabits(tester);
    final timer = c.read(habitTimerProvider.notifier);
    await timer.start(habit(c, 'Read'));
    await pass(tester, const Duration(minutes: 7));
    expect(await timer.start(habit(c, 'Walk')), isNull);
    await settle(tester);
    expect(saved(c, 'Read'), 7);
    expect(find.text('7/20 min'), findsOneWidget);
    expect(find.text('30:00'), findsOneWidget);
    expect(alerts.calls.last, 'Walk rings 21:07');
    await timer.pause();
  });

  testWidgets('keeps time while the app is closed', (tester) async {
    var c = await withHabits(tester);
    await c.read(habitTimerProvider.notifier).start(habit(c, 'Read'));
    await tester.pumpWidget(const SizedBox());
    c.dispose();

    now = now.add(const Duration(minutes: 6));
    store = await DaybookStore.open();
    c = await launch(tester);
    expect(find.text('14:00'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    c.dispose();

    // The goal passed while the app was closed.
    now = now.add(const Duration(hours: 1));
    store = await DaybookStore.open();
    c = await launch(tester);
    await settle(tester);
    expect(saved(c, 'Read'), 20);
    expect(find.text('1 of 2 done'), findsOneWidget);
    expect(alerts.calls.last, 'Read done late');
  });

  testWidgets('a timer past midnight counts for the day it started', (tester) async {
    now = DateTime(2026, 10, 26, 23, 50);
    final c = await withHabits(tester);
    await c.read(habitTimerProvider.notifier).start(habit(c, 'Read'));
    now = now.add(const Duration(minutes: 20));
    c.read(nowProvider.notifier).refresh();
    await tester.pump(const Duration(minutes: 20));
    await settle(tester);
    expect(saved(c, 'Read'), 20);
    expect(saved(c, 'Read', DateTime(2026, 10, 27)), isNull);
    expect(find.text('0/20 min'), findsOneWidget);
    expect(habit(c, 'Read').streakBeforeToday, 1);
  });

  testWidgets('a timer left paused yesterday starts fresh today', (tester) async {
    final c = await withHabits(tester);
    final timer = c.read(habitTimerProvider.notifier);
    await timer.start(habit(c, 'Read'));
    await pass(tester, const Duration(minutes: 4));
    await timer.pause();
    now = now.add(const Duration(days: 1));
    c.read(nowProvider.notifier).refresh();
    await settle(tester);
    expect(find.text('0/20 min'), findsOneWidget);
    await timer.start(habit(c, 'Read'));
    await settle(tester);
    expect(find.text('20:00'), findsOneWidget);
    await timer.pause();
    expect(saved(c, 'Read'), 4);
  });

  testWidgets('follows changes to the habit', (tester) async {
    final c = await withHabits(tester);
    final timer = c.read(habitTimerProvider.notifier);
    await timer.start(habit(c, 'Read'));
    await pass(tester, const Duration(minutes: 5));
    await c.read(habitsProvider.notifier).update(habit(c, 'Read').copyWith(target: 10));
    await settle(tester);
    expect(find.text('05:00'), findsOneWidget);
    expect(alerts.calls.last, 'Read rings 20:40');

    await c.read(habitsProvider.notifier).setArchived(habit(c, 'Read').id, archived: true);
    await settle(tester);
    expect(c.read(habitTimerProvider), isNull);
    expect(saved(c, 'Read'), 5);

    await timer.start(habit(c, 'Walk'));
    await c.read(habitsProvider.notifier).delete(habit(c, 'Walk').id);
    await settle(tester);
    expect(c.read(habitTimerProvider), isNull);
    expect(alerts.calls.last, 'stopped');
  });

  testWidgets('offers on-time alerts only when the phone would be late', (tester) async {
    alerts.exact = false;
    final c = await withHabits(tester);
    await tapLabel(tester, 'Start timer: Read');
    final offer = find.textContaining('allow on-time alerts');
    expect(offer, findsOneWidget);
    await tester.tap(offer);
    await settle(tester);
    expect(offer, findsNothing);
    expect(alerts.calls.last, 'Read rings 20:50');
    await c.read(habitTimerProvider.notifier).pause();
  });

  testWidgets('small phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final c = await withHabits(tester, size: const Size(320, 568));
    await tester.ensureVisible(find.text('0/20 min'));
    await settle(tester);
    await tapLabel(tester, 'Start timer: Read');
    expect(tester.takeException(), isNull);
    await c.read(habitTimerProvider.notifier).pause();
  });

  testWidgets('golden: timer', (tester) async {
    final c = await withHabits(tester);
    await c.read(habitTimerProvider.notifier).adjust(habit(c, 'Walk'), 10);
    await tapLabel(tester, 'Start timer: Read');
    await pass(tester, const Duration(minutes: 7, seconds: 26));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/timer_running.png'));
    Navigator.of(tester.element(find.text('Pause'))).pop();
    await settle(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/timer_today.png'));
    await pass(tester, const Duration(minutes: 13));
    await tapLabel(tester, 'Read is done. Open timer');
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/timer_done.png'));
    c.read(routerProvider).go(Routes.habitDetail(habit(c, 'Walk').id));
    await settle(tester);
    expect(find.text('10/30 min'), findsOneWidget);
  });
}
