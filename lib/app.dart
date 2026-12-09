import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/habits/providers/habits_providers.dart';

class DaybookApp extends ConsumerWidget {
  const DaybookApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(habitsProvider, (_, _) {});
    ref.listen(todayLogsProvider, (_, _) {});
    return MaterialApp.router(
      title: 'Daybook',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
