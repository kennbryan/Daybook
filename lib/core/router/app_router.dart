import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/reset_password_screen.dart';
import '../../features/auth/providers/auth_providers.dart';
import '../../features/check_in/presentation/check_in_sheet.dart';
import '../../features/habits/presentation/habit_detail_screen.dart';
import '../../features/habits/presentation/habit_form_screen.dart';
import '../../features/habits/presentation/habits_screen.dart';
import '../../features/insights/presentation/insights_screen.dart';
import '../../features/profile/presentation/edit_profile_screen.dart';
import '../../features/profile/presentation/privacy_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/today/presentation/today_screen.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/coming_soon_screen.dart';
import '../widgets/quick_add_sheet.dart';
import 'routes.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Bridges Riverpod [authProvider] updates to GoRouter's [refreshListenable].
class _AuthRouterRefresh extends ChangeNotifier {
  void trigger() => notifyListeners();
}

/// Presents a route as a modal bottom sheet (used for the check-in).
class BottomSheetPage<T> extends Page<T> {
  const BottomSheetPage({required this.child, super.key, super.name});

  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) => ModalBottomSheetRoute<T>(
        settings: this,
        isScrollControlled: true,
        useSafeArea: true,
        modalBarrierColor: const Color(0xB33A3A40),
        builder: (_) => child,
      );
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRouterRefresh();
  ref.listen<AuthState>(authProvider, (prev, next) {
    final expiredChanged = next.sessionExpired != (prev?.sessionExpired ?? false);
    // Only on signing out: the sign-in screens leave by themselves, after offering
    // to add the data on this phone.
    final signedOut = !next.isAuthenticated && (prev?.isAuthenticated ?? false);
    if (expiredChanged || (ref.read(requireAuthProvider) && signedOut)) {
      refresh.trigger();
    }
  });
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.today,
    refreshListenable: refresh,
    redirect: (context, state) {
      final path = state.uri.path;
      final auth = ref.read(authProvider);
      final requireAuth = ref.read(requireAuthProvider);
      final onLogin = path == Routes.login || path == Routes.resetPassword;

      if (auth.sessionExpired && !onLogin) return Routes.login;
      if (requireAuth && !auth.isAuthenticated && !onLogin && path != Routes.privacy) return Routes.login;
      if (requireAuth && auth.isAuthenticated && onLogin) return Routes.today;
      if (path == '/') return Routes.today;
      return null;
    },
    routes: [
      GoRoute(
        path: Routes.login,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const LoginScreen(),
      ),
      GoRoute(
        path: Routes.resetPassword,
        parentNavigatorKey: _rootKey,
        builder: (_, s) => ResetPasswordScreen(email: s.extra is String ? s.extra! as String : ''),
      ),
      GoRoute(
        path: Routes.privacy,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const PrivacyScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => Scaffold(
          body: shell,
          bottomNavigationBar: AppBottomNav(
            activeIndex: shell.currentIndex,
            onTab: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
            onAdd: () => showQuickAddSheet(context),
          ),
        ),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.today, builder: (_, _) => const TodayScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.habits,
              builder: (_, _) => const HabitsScreen(),
              routes: [
                GoRoute(
                  path: 'new',
                  parentNavigatorKey: _rootKey,
                  builder: (_, _) => const HabitFormScreen(),
                ),
                GoRoute(
                  path: ':id',
                  parentNavigatorKey: _rootKey,
                  builder: (_, s) => Scaffold(body: HabitDetailScreen(habitId: s.pathParameters['id']!)),
                  routes: [
                    GoRoute(
                      path: 'edit',
                      parentNavigatorKey: _rootKey,
                      builder: (_, s) => HabitFormScreen(habitId: s.pathParameters['id']),
                    ),
                  ],
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.insights, builder: (_, _) => const InsightsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.profile,
              builder: (_, _) => const ProfileScreen(),
              routes: [
                GoRoute(
                  path: 'edit',
                  parentNavigatorKey: _rootKey,
                  builder: (_, _) => const EditProfileScreen(),
                ),
              ],
            ),
          ]),
        ],
      ),
      GoRoute(
        path: '/check-in/:date',
        parentNavigatorKey: _rootKey,
        pageBuilder: (_, s) => BottomSheetPage<void>(
          key: s.pageKey,
          child: CheckInSheet(mood: int.tryParse(s.uri.queryParameters['mood'] ?? '')),
        ),
      ),
    ],
    errorBuilder: (_, s) => ComingSoonScreen(
      title: 'Not found',
      fallbackRoute: Routes.today,
      message: 'Nothing lives at ${s.uri.path}.',
    ),
  );

  ref.onDispose(router.dispose);
  return router;
});
