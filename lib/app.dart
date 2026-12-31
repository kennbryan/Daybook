import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/data/account_sync.dart';
import 'core/data/daybook_store.dart';
import 'core/router/app_router.dart';
import 'core/service/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/format.dart';
import 'core/widgets/splash_gate.dart';
import 'features/auth/providers/auth_providers.dart';
import 'features/habits/providers/habit_timer_provider.dart';
import 'features/habits/providers/habits_providers.dart';
import 'features/profile/data/profile.dart';

/// Nobody is reminded while signed out of an app that needs an account.
final _reminderTimeProvider = Provider<String?>((ref) =>
    ref.watch(requireAuthProvider) && !ref.watch(authProvider).isAuthenticated
        ? null
        : ref.watch(currentUserProvider).checkInReminder);

class DaybookApp extends ConsumerStatefulWidget {
  const DaybookApp({super.key});

  @override
  ConsumerState<DaybookApp> createState() => _DaybookAppState();
}

class _DaybookAppState extends ConsumerState<DaybookApp> {
  late final AppLifecycleListener _lifecycle;
  Timer? _hourly;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      authProvider.select((s) => s.isAuthenticated ? s.user!.uid : null),
      (before, uid) {
        if (before == null && uid == null) return;
        // After the frame, so starting Firebase never delays the first screen.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(ref.read(accountSyncProvider.notifier).run());
        });
      },
      fireImmediately: true,
    );
    // Demo mode has a sample reminder that must not reach the phone.
    if (ref.read(daybookStoreProvider) != null) {
      ref.listenManual(
        _reminderTimeProvider,
        (_, time) => ref.read(reminderSchedulerProvider).apply(time),
        fireImmediately: true,
      );
    }
    _lifecycle = AppLifecycleListener(onResume: _refreshNow);
    _scheduleNextHour();
  }

  /// Keeps the date and greeting right when the app stays open past midnight
  /// or comes back the next day.
  void _refreshNow() {
    ref.read(nowProvider.notifier).refresh();
    _scheduleNextHour();
  }

  void _scheduleNextHour() {
    _hourly?.cancel();
    final now = ref.read(clockProvider)();
    final next = DateTime(now.year, now.month, now.day, now.hour + 1);
    _hourly = Timer(next.difference(now) + const Duration(seconds: 1), _refreshNow);
  }

  @override
  void dispose() {
    _hourly?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keep these alive while other tabs are open.
    ref.listen(habitsProvider, (_, _) {});
    ref.listen(todayLogsProvider, (_, _) {});
    ref.listen(habitTimerProvider, (_, _) {});
    return MaterialApp.router(
      title: 'Daybook',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: ref.watch(routerProvider),
      builder: (_, child) => SplashGate(enabled: ref.read(showSplashProvider), child: child!),
    );
  }
}
