import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:tubespab/core/data/daybook_store.dart';
import 'package:tubespab/core/network/api_client.dart';
import 'package:tubespab/core/network/api_config.dart';
import 'package:tubespab/core/router/app_router.dart';
import 'package:tubespab/core/router/routes.dart';
import 'package:tubespab/features/auth/data/auth_repository.dart';
import 'package:tubespab/features/auth/data/token_storage.dart';
import 'package:tubespab/features/auth/providers/auth_providers.dart';
import 'package:tubespab/features/habits/data/habit.dart';
import 'package:tubespab/features/habits/data/habit_history.dart';
import 'package:tubespab/features/profile/data/profile.dart';

import 'helpers.dart';

class _FakeBackend implements HttpClientAdapter {
  final calls = <String>[];
  Map<String, dynamic> user = {
    'uid': 'u_ghilman',
    'displayName': 'Ghilman Faza',
    'username': 'ghilman',
    'email': 'ghilman@daybook.app',
    'timezone': 'Asia/Jakarta',
    'checkInReminder': '21:00',
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? body,
    Future<void>? cancel,
  ) async {
    calls.add('${options.method} ${options.path}');
    final headers = {Headers.contentTypeHeader: ['application/json']};

    if (options.path == '/api/auth/login') {
      final data = (options.data as Map).cast<String, dynamic>();
      if (data['password'] != 'secret123') {
        return ResponseBody.fromString(
          jsonEncode({'error': 'Invalid email or password'}),
          401,
          headers: headers,
        );
      }
      return ResponseBody.fromString(
        jsonEncode({'token': 'jwt-token-1', 'user': user}),
        200,
        headers: headers,
      );
    }

    if (options.path == '/api/auth/register') {
      final data = (options.data as Map).cast<String, dynamic>();
      user = {
        'uid': 'u_registered',
        'displayName': data['displayName'],
        'username': data['username'],
        'email': data['email'],
        'timezone': 'Asia/Jakarta',
        'checkInReminder': '21:00',
      };
      return ResponseBody.fromString(
        jsonEncode({'token': 'jwt-token-reg', 'user': user}),
        201,
        headers: headers,
      );
    }

    if (options.path == '/api/auth/forgot-password') {
      return ResponseBody.fromString(jsonEncode({'ok': true}), 202, headers: headers);
    }

    if (options.path == '/api/auth/reset-password') {
      final right = (options.data as Map)['code'] == '12345678';
      return ResponseBody.fromString(
        jsonEncode(right
            ? {'token': 'jwt-token-reset', 'user': user}
            : {'error': 'This code is wrong or expired.', 'detail': {'code': 'Wrong or expired code.'}}),
        right ? 200 : 422,
        headers: headers,
      );
    }

    if (options.path == '/api/auth/logout') {
      return ResponseBody.fromString('', 204);
    }

    if (options.path == '/api/profile' && options.method == 'PATCH') {
      final patch = (options.data as Map).cast<String, dynamic>();
      user = {...user, ...patch};
      return ResponseBody.fromString(jsonEncode({'user': user}), 200, headers: headers);
    }

    return ResponseBody.fromString(jsonEncode({'user': user}), 200, headers: headers);
  }

  @override
  void close({bool force = false}) {}
}

List<Override> _backendOverrides(
  _FakeBackend backend,
  MemoryTokenStorage storage, {
  bool requireAuth = false,
}) {
  final authDio = createApiDio(baseUrl: 'https://api.daybook.test', adapter: backend);
  return [
    apiBaseUrlProvider.overrideWithValue('https://api.daybook.test'),
    tokenStorageProvider.overrideWithValue(storage),
    requireAuthProvider.overrideWithValue(requireAuth),
    authRepositoryProvider.overrideWithValue(
      RemoteAuthRepository(baseUrl: 'https://api.daybook.test', dio: authDio),
    ),
    apiClientProvider.overrideWith((ref) {
      return createApiDio(
        baseUrl: 'https://api.daybook.test',
        readToken: () => ref.read(authProvider).token,
        onUnauthorized: () => ref.read(authProvider.notifier).handleUnauthorized(),
        adapter: backend,
      );
    }),
  ];
}

void main() {
  testWidgets('Login validates fields, signs in, persists token, and signs out', (tester) async {
    final backend = _FakeBackend();
    final storage = MemoryTokenStorage();
    await pumpDaybook(tester, overrides: _backendOverrides(backend, storage));

    await tapLabel(tester, 'Profile');
    expect(find.text('Demo mode'), findsOneWidget);
    expect(find.text('Sign in or create account'), findsOneWidget);

    await tester.tap(find.text('Sign in or create account'));
    await settle(tester);

    // Submitting empty form fails validation without calling API.
    await tester.tap(find.text('Sign in').last);
    await tester.pump();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Password must be at least 8 characters.'), findsOneWidget);
    expect(backend.calls, isEmpty);

    // Valid credentials sign in and update Profile + Today greeting.
    await tester.enterText(find.byType(TextFormField).at(0), 'ghilman@daybook.app');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.text('Sign in').last);
    await settle(tester);

    expect(storage.value, 'jwt-token-1');
    expect(find.text('Ghilman Faza'), findsOneWidget);
    expect(find.text('Signed in'), findsOneWidget);

    await tapLabel(tester, 'Today');
    expect(find.text('Good evening, Ghilman'), findsOneWidget);

    // Edit profile via PATCH /api/profile.
    await tapLabel(tester, 'Profile');
    await tapLabel(tester, 'Edit profile');
    await tester.enterText(find.byType(TextFormField).first, 'Ghilman Updated');
    await tester.tap(find.text('Asia/Makassar'));
    await tester.pump();
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await settle(tester);

    expect(backend.calls, contains('PATCH /api/profile'));
    expect(find.text('Ghilman Updated'), findsOneWidget);
    expect(find.text('Asia/Makassar'), findsOneWidget);

    // Sign out removes token and returns to Demo mode.
    await tester.ensureVisible(find.text('Sign out'));
    await tester.tap(find.text('Sign out'));
    await settle(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Sign out'));
    await settle(tester);

    expect(storage.value, isNull);
    expect(find.text('Demo mode'), findsOneWidget);
  });

  testWidgets('requireAuth redirects unauthenticated user to Login and allows registration', (tester) async {
    final backend = _FakeBackend();
    final storage = MemoryTokenStorage();
    await pumpDaybook(tester, overrides: _backendOverrides(backend, storage, requireAuth: true));

    // Redirected straight to /login.
    expect(find.text('Sign in to sync your habits'), findsOneWidget);

    // Switch to register mode and create an account.
    await tester.tap(find.text("Don't have an account? Create one"));
    await settle(tester);

    await tester.enterText(find.byType(TextFormField).at(0), 'Siti Rahma');
    await tester.enterText(find.byType(TextFormField).at(1), 'siti_r');
    await tester.enterText(find.byType(TextFormField).at(2), 'siti@daybook.app');
    await tester.enterText(find.byType(TextFormField).at(3), 'Password123!');
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await settle(tester);

    expect(storage.value, 'jwt-token-reg');
    expect(find.text('Good evening, Siti'), findsOneWidget);
  });

  testWidgets('the app opens only after signing in, and closes again on signing out or deleting', (tester) async {
    final storage = MemoryTokenStorage();
    final device = DaybookStore.inMemory();
    await device.addHabit(HabitRecord(
      habit: const Habit(id: 'local', name: 'Read', icon: 'book', color: 'sky'),
      createdOn: DateTime(2026, 10, 20),
    ));
    final c = await pumpDaybook(tester, overrides: [
      ..._backendOverrides(_FakeBackend(), storage, requireAuth: true),
      daybookStoreProvider.overrideWithValue(device),
    ]);
    for (final route in [Routes.today, Routes.habits, Routes.habitNew, Routes.profile]) {
      c.read(routerProvider).go(route);
      await settle(tester);
      expect(find.text('Sign in to sync your habits'), findsOneWidget, reason: route);
    }

    Future<void> signIn() async {
      await tester.enterText(find.byType(TextFormField).at(0), 'ghilman@daybook.app');
      await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
      await tester.ensureVisible(find.text('Sign in').last);
      await tester.tap(find.text('Sign in').last);
      await settle(tester);
      // What was entered before accounts were needed is still offered.
      expect(find.textContaining('You have 1 habit on this phone.'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await settle(tester);
      expect(find.text('Good evening, Ghilman'), findsOneWidget);
      await tapLabel(tester, 'Profile');
    }

    await signIn();
    // The username is shown, but only the name can be changed.
    await tapLabel(tester, 'Edit profile');
    expect(find.text('@ghilman'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
    await tapLabel(tester, 'Back');

    await tester.ensureVisible(find.text('Sign out'));
    await tester.tap(find.text('Sign out'));
    await settle(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Sign out'));
    await settle(tester);
    expect(find.text('Sign in to sync your habits'), findsOneWidget);

    await signIn();
    await tester.ensureVisible(find.text('Delete account'));
    await tester.tap(find.text('Delete account'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'secret123');
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(storage.value, isNull);
    expect(find.text('Sign in to sync your habits'), findsOneWidget);
    expect(find.text('Account deleted'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signing in offers to add the habits already on the phone', (tester) async {
    final backend = _FakeBackend();
    final device = DaybookStore.inMemory();
    await device.addHabit(HabitRecord(
      habit: const Habit(id: 'local', name: 'Read', icon: 'book', color: 'sky'),
      createdOn: DateTime(2026, 10, 20),
    ));
    final c = await pumpDaybook(tester, overrides: [
      ..._backendOverrides(backend, MemoryTokenStorage()),
      daybookStoreProvider.overrideWithValue(device),
    ]);
    c.read(routerProvider).push(Routes.login).ignore();
    await settle(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'ghilman@daybook.app');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.ensureVisible(find.text('Sign in').last);
    await tester.tap(find.text('Sign in').last);
    await settle(tester);
    expect(find.textContaining('You have 1 habit on this phone.'), findsOneWidget);

    // Skipping keeps it on the phone, and Profile offers it again.
    await tester.tap(find.text('Not now'));
    await settle(tester);
    expect(device.habits, hasLength(1));
    c.read(routerProvider).go(Routes.profile);
    await settle(tester);
    await tester.ensureVisible(find.text('Add data from this phone'));
    await settle(tester);
    await tester.tap(find.text('Add data from this phone'));
    await settle(tester);
    await tester.tap(find.text('Add'));
    await settle(tester);
    expect(backend.calls, contains('POST /api/import'));
    expect(device.habits, isEmpty);
    expect(find.text('Add data from this phone'), findsNothing);
  });

  for (final requireAuth in [true, false]) {
    testWidgets('a forgotten password is reset with the emailed code (requireAuth: $requireAuth)', (tester) async {
      final storage = MemoryTokenStorage();
      final c = await pumpDaybook(tester,
          size: const Size(360, 740), overrides: _backendOverrides(_FakeBackend(), storage, requireAuth: requireAuth));
      if (!requireAuth) {
        c.read(routerProvider).go(Routes.profile);
        await settle(tester);
        await tester.tap(find.text('Sign in or create account'));
        await settle(tester);
      }
      await tester.enterText(find.byType(TextFormField).at(0), 'ghilman@daybook.app');
      await tester.ensureVisible(find.text('Forgot password?'));
      await tester.tap(find.text('Forgot password?'));
      await settle(tester);
      expect(find.text('ghilman@daybook.app'), findsOneWidget);
      await tester.tap(find.text('Send code'));
      await settle(tester);

      await tester.enterText(find.byKey(const ValueKey('code')), '87654321');
      await tester.enterText(find.byKey(const ValueKey('password')), 'New-Secret1!');
      await tester.tap(find.text('Save new password'));
      await settle(tester);
      expect(find.text('Wrong or expired code.'), findsOneWidget);
      expect(storage.value, isNull);

      await tester.enterText(find.byKey(const ValueKey('code')), '12345678');
      await tester.tap(find.text('Save new password'));
      await settle(tester);
      expect(storage.value, 'jwt-token-reset');
      expect(c.read(authProvider).isAuthenticated, isTrue);
      // Back where signing in started, not on the sign-in screen.
      expect(find.text('Forgot password?'), findsNothing);
      expect(find.text(requireAuth ? 'Good evening, Ghilman' : 'Signed in'), findsOneWidget);
    });
  }

  testWidgets('401 session expiration redirects to Login with warning notice', (tester) async {
    final backend = _FakeBackend();
    final storage = MemoryTokenStorage('jwt-token-1');
    const signedInUser = UserProfile(
      uid: 'u_ghilman',
      displayName: 'Ghilman Faza',
      username: 'ghilman',
      email: 'ghilman@daybook.app',
    );
    final c = await pumpDaybook(
      tester,
      overrides: [
        ..._backendOverrides(backend, storage),
        initialAuthStateProvider.overrideWithValue(
          const AuthState.authenticated(token: 'jwt-token-1', user: signedInUser),
        ),
      ],
    );

    expect(find.text('Good evening, Ghilman'), findsOneWidget);

    await c.read(authProvider.notifier).handleUnauthorized();
    await settle(tester);

    expect(storage.value, isNull);
    expect(find.text('Your session expired. Please sign in again.'), findsOneWidget);
  });

  testWidgets('Login and EditProfile render without overflow on 360-wide phone', (tester) async {
    final c = await pumpDaybook(tester, size: const Size(360, 740));
    final router = c.read(routerProvider);

    for (final route in [Routes.login, Routes.resetPassword, Routes.privacy, Routes.profile, Routes.profileEdit]) {
      router.go(route);
      await settle(tester);
      expect(tester.takeException(), isNull, reason: route);
    }
  });
}
