import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tubespab/core/data/daybook_store.dart';
import 'package:tubespab/core/router/app_router.dart';
import 'package:tubespab/core/router/routes.dart';
import 'package:tubespab/core/utils/format.dart';
import 'package:tubespab/features/check_in/providers/check_in_providers.dart';
import 'package:tubespab/features/habits/data/habit.dart';
import 'package:tubespab/features/habits/providers/habits_providers.dart';

import 'helpers.dart';

const _walk = Habit(id: '', name: 'Walk', icon: 'walk', color: 'mint');
const _water = Habit(id: '', name: 'Water', icon: 'droplet', color: 'sky', type: HabitType.count, target: 2, unit: 'cups');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  var now = designNow;
  setUp(() => now = designNow);

  /// Opens the saved data in a fresh container, like restarting the app.
  Future<ProviderContainer> launch() async {
    final store = await DaybookStore.open();
    final c = ProviderContainer(overrides: [
      daybookStoreProvider.overrideWithValue(store),
      clockProvider.overrideWithValue(() => now),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('a new install starts empty, without sample data', () async {
    final c = await launch();
    expect(c.read(habitsProvider), isEmpty);
    expect(c.read(todayJournalProvider), isNull);
    expect(c.read(checkInProvider).canSave, isFalse);
    expect(c.read(habitsOverviewProvider).perfectDays, 0);
  });

  test('habits, logs and check-ins survive a restart', () async {
    var c = await launch();
    await c.read(habitsProvider.notifier).create(_walk);
    await c.read(todayLogsProvider.notifier).toggle(c.read(habitsProvider).single);
    c.listen(checkInProvider, (_, _) {});
    c.read(checkInProvider.notifier)
      ..setMood(4)
      ..setEnergy(3)
      ..setNote('Good one');
    expect(await c.read(checkInProvider.notifier).save(), isNull);

    c = await launch();
    expect(c.read(habitsProvider).single.name, 'Walk');
    expect(c.read(todayProgressProvider).perfect, isTrue);
    expect(c.read(todayJournalProvider)!.note, 'Good one');
  });

  test('a new day resets today and carries the streak over', () async {
    final c = await launch();
    await c.read(habitsProvider.notifier).create(_walk);
    await c.read(todayLogsProvider.notifier).toggle(c.read(habitsProvider).single);

    now = designNow.add(const Duration(days: 1));
    c.read(nowProvider.notifier).refresh();
    expect(c.read(todayProgressProvider).done, 0);
    expect(c.read(habitsProvider).single.streakBeforeToday, 1);
    expect(c.read(todayJournalProvider), isNull);
  });

  test('rapid taps are all kept', () async {
    var c = await launch();
    await c.read(habitsProvider.notifier).create(_walk);
    await c.read(habitsProvider.notifier).create(_water);
    final [walk, water] = c.read(habitsProvider);
    final logs = c.read(todayLogsProvider.notifier);
    await Future.wait([logs.toggle(walk), logs.increment(water), logs.increment(water)]);
    c = await launch();
    expect(c.read(todayLogsProvider), {walk.id: 1, water.id: 2});
  });

  test('changing a target re-evaluates today', () async {
    var c = await launch();
    await c.read(habitsProvider.notifier).create(_water);
    final water = c.read(habitsProvider).single;
    await c.read(todayLogsProvider.notifier).increment(water);
    await c.read(todayLogsProvider.notifier).increment(water);
    await c.read(habitsProvider.notifier).update(water.copyWith(target: 5));
    now = designNow.add(const Duration(days: 1));
    c = await launch();
    expect(c.read(habitsProvider).single.streakBeforeToday, 0);
  });

  test('archive, restore and delete are saved', () async {
    var c = await launch();
    await c.read(habitsProvider.notifier).create(_walk);
    final id = c.read(habitsProvider).single.id;
    await c.read(habitsProvider.notifier).setArchived(id, archived: true);
    c = await launch();
    expect(c.read(activeHabitsProvider), isEmpty);
    await c.read(habitsProvider.notifier).setArchived(id, archived: false);
    c = await launch();
    expect(c.read(activeHabitsProvider), hasLength(1));
    await c.read(habitsProvider.notifier).delete(id);
    c = await launch();
    expect(c.read(habitsProvider), isEmpty);
  });

  test('restoring respects the 15-habit limit', () async {
    final c = await launch();
    final ctrl = c.read(habitsProvider.notifier);
    await ctrl.create(_walk);
    final id = c.read(habitsProvider).single.id;
    await ctrl.setArchived(id, archived: true);
    for (var i = 0; i < maxActiveHabits; i++) {
      await ctrl.create(_walk);
    }
    expect(await ctrl.setArchived(id, archived: false), isNotNull);
    expect(c.read(activeHabitsProvider), hasLength(maxActiveHabits));
  });

  test('damaged data is set aside, not overwritten', () async {
    SharedPreferences.setMockInitialValues({DaybookStore.storageKey: '{"habits": [{"id": 1}]}'});
    final store = await DaybookStore.open();
    expect(store.habits, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(DaybookStore.damagedKey), '{"habits": [{"id": 1}]}');
  });

  testWidgets('first run: empty screens, add a name, create, check off, archive, restore', (tester) async {
    final store = await DaybookStore.open();
    final c = await pumpDaybook(tester,
        size: const Size(360, 740), overrides: [daybookStoreProvider.overrideWithValue(store)]);
    final router = c.read(routerProvider);
    for (final r in [Routes.habits, Routes.insights, Routes.profile, Routes.today]) {
      router.go(r);
      await settle(tester);
      expect(tester.takeException(), isNull, reason: r);
      expect(find.textContaining('Raka'), findsNothing, reason: r);
    }
    expect(find.text('Good evening'), findsOneWidget);
    expect(find.text('Nothing scheduled today'), findsOneWidget);

    await tapLabel(tester, 'Your profile');
    await tapLabel(tester, 'Edit profile');
    expect(find.text('Username'), findsNothing);
    await tester.enterText(find.byType(TextFormField), 'Sari Dewi');
    await tester.tap(find.text('Save changes'));
    await settle(tester);
    expect(find.text('Sari Dewi'), findsOneWidget);
    // Let the "Profile updated" message go; it covers the button used below.
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);

    await tapLabel(tester, 'Habits');
    await tapLabel(tester, 'New habit');
    await tester.enterText(find.byType(TextField).first, 'Meditate');
    await settle(tester);
    await tester.ensureVisible(find.text('Create habit'));
    await settle(tester);
    await tester.tap(find.text('Create habit'));
    await settle(tester);

    await tapLabel(tester, 'Today');
    expect(find.text('Good evening, Sari'), findsOneWidget);
    await tapLabel(tester, 'Mark done: Meditate');
    expect(find.text('Perfect day. Nice work!'), findsOneWidget);
    expect(find.text('1-day streak'), findsOneWidget);

    await tapLabel(tester, 'Habits');
    await tester.ensureVisible(find.text('Meditate'));
    await settle(tester);
    await tapLabel(tester, 'Meditate, 1-day streak');
    await tester.ensureVisible(find.text('Archive'));
    await tester.tap(find.text('Archive'));
    await settle(tester);
    await tapLabel(tester, 'Back');
    expect(find.text('No habits yet. Start with one small thing.'), findsOneWidget);
    await tester.ensureVisible(find.text('Archived'));
    await settle(tester);
    await tapLabel(tester, 'Archived');
    await tapLabel(tester, 'Meditate, 1-day streak');
    await tester.ensureVisible(find.text('Unarchive'));
    await tester.tap(find.text('Unarchive'));
    await settle(tester);
    expect(c.read(activeHabitsProvider), hasLength(1));
  });
}
