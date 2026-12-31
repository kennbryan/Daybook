// Screenshots of every designed screen at 390×844, for side-by-side review
// against the design canvas (handoff §14).
//
//   flutter test test/golden_test.dart --update-goldens   # regenerate
//   flutter test test/golden_test.dart                    # compare

@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tubespab/core/router/app_router.dart';
import 'package:tubespab/core/router/routes.dart';
import 'package:tubespab/core/widgets/splash_gate.dart';

import 'helpers.dart';

void main() {
  final screens = <String, String>{
    'today': Routes.today,
    'habits': Routes.habits,
    'insights': Routes.insights,
    'profile': Routes.profile,
    'login': Routes.login,
    'new_habit': Routes.habitNew,
  };

  for (final e in screens.entries) {
    testWidgets('golden: ${e.key}', (tester) async {
      final c = await pumpDaybook(tester);
      c.read(routerProvider).go(e.value);
      await settle(tester);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${e.key}.png'));
    });
  }

  testWidgets('golden: splash', (tester) async {
    await pumpDaybook(tester, overrides: [showSplashProvider.overrideWithValue(true)], waitForSplash: false);
    for (final (name, time) in [('start', 0), ('name', 1450), ('opening', 480)]) {
      await tester.pump(Duration(milliseconds: time));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/splash_$name.png'));
    }
    await settle(tester);
    expect(find.text('2 of 5 done').hitTestable(), findsOneWidget);
  });

  testWidgets('golden: check-in', (tester) async {
    final c = await pumpDaybook(tester);
    c.read(routerProvider).push(Routes.checkIn());
    await settle(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/check_in.png'));
  });
}
