import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tubespab/core/router/app_router.dart';
import 'package:tubespab/core/router/routes.dart';

import 'helpers.dart';

void main() {
  testWidgets('Today: check-offs update progress and streaks instantly', (tester) async {
    await pumpDaybook(tester);

    expect(find.text('Good evening, Raka'), findsOneWidget);
    expect(find.text('Monday, 26 October'), findsOneWidget);
    expect(find.text('2 of 5 done'), findsOneWidget);
    expect(find.text('3 more for a perfect day'), findsOneWidget);
    expect(find.text('6-day streak'), findsOneWidget);

    await tapLabel(tester, 'Mark done: 10-min walk');
    expect(find.text('3 of 5 done'), findsOneWidget);
    expect(find.text('7-day streak'), findsOneWidget);
    expect(bySemantics('Undo 10-min walk'), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tapLabel(tester, 'Add one glass');
    }
    expect(find.text('8/8'), findsOneWidget);
    expect(find.text('4 of 5 done'), findsOneWidget);

    await tapLabel(tester, 'Mark done: No phone after 22:00');
    expect(find.text('Perfect day. Nice work!'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
  });

  testWidgets('Check-in: nudge follows mood, save updates the Today tile', (tester) async {
    await pumpDaybook(tester);

    await tester.ensureVisible(find.text('How was today?'));
    await tester.tap(find.text('How was today?'));
    await settle(tester);
    expect(find.text('Save check-in'), findsOneWidget);
    expect(find.textContaining('Rough day?'), findsOneWidget);

    await tapLabel(tester, 'Good');
    expect(find.textContaining('Rough day?'), findsNothing);
    await tapLabel(tester, 'Awful');
    expect(find.textContaining('Rough day?'), findsOneWidget);

    await tapLabel(tester, 'More sleep');
    expect(find.text('6 h'), findsOneWidget);

    await tester.tap(find.text('Save check-in'));
    await settle(tester);
    expect(find.text('Save check-in'), findsNothing);
    expect(find.text('Checked in'), findsOneWidget);
    expect(find.textContaining('Mood: Awful'), findsOneWidget);
  });

  testWidgets('Check-in: nudge hides once the walk is done', (tester) async {
    await pumpDaybook(tester);
    await tapLabel(tester, 'Mark done: 10-min walk');
    await tester.ensureVisible(find.text('How was today?'));
    await tester.tap(find.text('How was today?'));
    await settle(tester);
    expect(find.textContaining('Rough day?'), findsNothing);
  });

  testWidgets('Habits: list reflects today and opens detail', (tester) async {
    await pumpDaybook(tester);
    await tapLabel(tester, 'Habits');

    expect(find.text('Last 12 weeks'), findsOneWidget);
    expect(find.text('86%'), findsOneWidget);
    expect(find.text('Aug – Oct'), findsOneWidget);
    expect(bySemantics('10-min walk, 6-day streak'), findsOneWidget);

    await tapLabel(tester, 'Today');
    await tapLabel(tester, 'Mark done: 10-min walk');
    await tapLabel(tester, 'Habits');
    expect(bySemantics('10-min walk, 7-day streak'), findsOneWidget);

    await tapLabel(tester, 'Read 20 pages, 12-day streak');
    expect(find.text('12 days'), findsOneWidget);
    expect(find.text('Current streak · best 21'), findsOneWidget);
    expect(find.textContaining('+0.3'), findsOneWidget);
  });

  testWidgets('Habits: create a habit and see it on Today', (tester) async {
    await pumpDaybook(tester);
    await tapLabel(tester, 'Habits');
    await tapLabel(tester, 'New habit');

    await tester.enterText(find.byType(TextField).first, 'Meditate');
    await settle(tester);
    await tester.ensureVisible(find.text('Create habit'));
    await tester.tap(find.text('Create habit'));
    await settle(tester);

    expect(bySemantics('Meditate, 0-day streak'), findsOneWidget);
    await tapLabel(tester, 'Today');
    expect(find.text('2 of 6 done'), findsOneWidget);
  });

  testWidgets('Insights: renders the chart and regenerates', (tester) async {
    await pumpDaybook(tester);
    await tapLabel(tester, 'Insights');

    expect(find.text('Week 44 · last 30 days'), findsOneWidget);
    expect(find.text('+0.9'), findsOneWidget);
    expect(find.text('+38 min'), findsOneWidget);

    await tester.tap(bySemantics('Regenerate insight'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Reading your last 30 days…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(find.textContaining('Walking is your mood lever'), findsOneWidget);
  });

  testWidgets('Layouts do not overflow on a 360-wide phone', (tester) async {
    final c = await pumpDaybook(tester, size: const Size(360, 740));
    final router = c.read(routerProvider);
    for (final r in [Routes.today, Routes.habits, Routes.insights, Routes.profile, Routes.habitNew]) {
      router.go(r);
      await settle(tester);
      expect(tester.takeException(), isNull, reason: r);
    }
    router.go(Routes.today);
    await settle(tester);
    router.push(Routes.checkIn());
    await settle(tester);
    expect(tester.takeException(), isNull, reason: 'check-in');
    expect(GoRouter.of(tester.element(find.text('Save check-in'))), isNotNull);
  });
}
