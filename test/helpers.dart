import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:tubespab/app.dart';
import 'package:tubespab/core/theme/app_theme.dart';
import 'package:tubespab/core/utils/format.dart';
import 'package:tubespab/features/quotes/data/quote.dart';
import 'package:tubespab/features/quotes/data/quote_repository.dart';

const sampleQuote = Quote(
  id: 932,
  text: 'You don\'t have to be great to start, but you have to start to be great',
  author: 'Zig Ziglar',
);

/// Monday 26 October 2026, 20:30 — the moment the design canvas depicts.
final designNow = DateTime(2026, 10, 26, 20, 30);

var _fontsLoaded = false;

/// Loads the bundled Plus Jakarta Sans so text renders for real (not Ahem).
Future<void> loadAppFonts() async {
  if (_fontsLoaded) return;
  final loader = FontLoader(AppText.family);
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    loader.addFont(rootBundle.load('assets/fonts/PlusJakartaSans-$w.ttf'));
  }
  await loader.load();
  _fontsLoaded = true;
}

/// Pumps the full app in the design's 390×844 frame.
Future<ProviderContainer> pumpDaybook(
  WidgetTester tester, {
  List<Override> overrides = const [],
  Size size = const Size(390, 844),
  bool waitForSplash = true,
  DateTime Function()? clock,
}) async {
  await loadAppFonts();
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(
    overrides: [
      clockProvider.overrideWithValue(clock ?? () => designNow),
      // Widget tests have no network: use a fixed quote instead of DummyJSON.
      quoteOfTheDayProvider.overrideWith((ref) async => sampleQuote),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const DaybookApp()));
  if (waitForSplash) await settle(tester);
  return container;
}

/// pumpAndSettle plus a real-time wait so async SVG decoding finishes.
Future<void> settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pumpAndSettle();
}

Finder bySemantics(String label) => find.bySemanticsLabel(label);

/// Taps a widget found by its semantics label.
Future<void> tapLabel(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await settle(tester);
}
