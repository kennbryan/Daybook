import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tubespab/core/network/api_client.dart';
import 'package:tubespab/core/network/api_config.dart';
import 'package:tubespab/core/network/api_exception.dart';
import 'package:tubespab/features/auth/data/auth_repository.dart';
import 'package:tubespab/features/auth/data/token_storage.dart';
import 'package:tubespab/features/auth/providers/auth_providers.dart';
import 'package:tubespab/features/profile/data/profile.dart';

class _FakeAuthServer implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  bool rejectToken = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? body,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    final path = options.path;
    final jsonHeaders = {Headers.contentTypeHeader: ['application/json']};

    if (path == '/api/auth/login') {
      final data = options.data as Map<String, dynamic>;
      if (data['password'] != 'secret123') {
        return ResponseBody.fromString(
          jsonEncode({'error': 'Invalid email or password'}),
          401,
          headers: jsonHeaders,
        );
      }
      return ResponseBody.fromString(
        jsonEncode({
          'token': 'jwt-ghilman-1',
          'user': {
            'uid': 'u_ghilman',
            'displayName': 'Ghilman Faza',
            'username': 'ghilman',
            'email': data['email'],
            'timezone': 'Asia/Jakarta',
            'checkInReminder': '21:30',
          },
        }),
        200,
        headers: jsonHeaders,
      );
    }

    if (path == '/api/auth/register') {
      final data = options.data as Map<String, dynamic>;
      return ResponseBody.fromString(
        jsonEncode({
          'token': 'jwt-new-user',
          'user': {
            'uid': 'u_new',
            'displayName': data['displayName'],
            'username': data['username'],
            'email': data['email'],
          },
        }),
        201,
        headers: jsonHeaders,
      );
    }

    if (path == '/api/auth/me') {
      final auth = options.headers['Authorization'];
      if (rejectToken || auth != 'Bearer jwt-ghilman-1') {
        return ResponseBody.fromString(
          jsonEncode({'error': 'Unauthorized'}),
          401,
          headers: jsonHeaders,
        );
      }
      return ResponseBody.fromString(
        jsonEncode({
          'user': {
            'uid': 'u_ghilman',
            'displayName': 'Ghilman Faza',
            'username': 'ghilman',
            'email': 'ghilman@daybook.app',
          },
        }),
        200,
        headers: jsonHeaders,
      );
    }

    if (path == '/api/auth/logout') {
      return ResponseBody.fromString('', 204);
    }

    if (path == '/api/protected') {
      if (rejectToken) {
        return ResponseBody.fromString(
          jsonEncode({'error': 'Token expired'}),
          401,
          headers: jsonHeaders,
        );
      }
      return ResponseBody.fromString(jsonEncode({'ok': true}), 200, headers: jsonHeaders);
    }

    return ResponseBody.fromString(jsonEncode({'error': 'Not found'}), 404, headers: jsonHeaders);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('UserProfile JSON', () {
    test('parses fromJson and serializes toJson cleanly', () {
      final user = UserProfile.fromJson({
        'id': 42,
        'name': 'Ghilman Faza',
        'email': 'ghilman@telkomuniversity.ac.id',
        'timezone': 'Asia/Makassar',
        'check_in_reminder': '20:30',
      });

      expect(user.uid, '42');
      expect(user.displayName, 'Ghilman Faza');
      expect(user.firstName, 'Ghilman');
      expect(user.username, 'ghilman');
      expect(user.email, 'ghilman@telkomuniversity.ac.id');
      expect(user.timezone, 'Asia/Makassar');
      expect(user.checkInReminder, '20:30');

      final json = user.toJson();
      expect(json['displayName'], 'Ghilman Faza');
      expect(json['checkInReminder'], '20:30');
    });
  });

  group('AuthController & Secure Token flow', () {
    late _FakeAuthServer server;
    late MemoryTokenStorage storage;
    late ProviderContainer container;

    setUp(() {
      server = _FakeAuthServer();
      storage = MemoryTokenStorage();
      final authDio = createApiDio(baseUrl: 'https://api.daybook.test', adapter: server);
      container = ProviderContainer(
        overrides: [
          apiBaseUrlProvider.overrideWithValue('https://api.daybook.test'),
          tokenStorageProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(
            RemoteAuthRepository(baseUrl: 'https://api.daybook.test', dio: authDio),
          ),
        ],
      );
    });

    tearDown(() => container.dispose());

    test('falls back to sample profile when signed out', () {
      expect(container.read(authProvider).isAuthenticated, isFalse);
      expect(container.read(currentUserProvider).displayName, 'Raka Pratama');
    });

    test('login persists token to TokenStorage and updates currentUserProvider', () async {
      await container
          .read(authProvider.notifier)
          .login(email: 'ghilman@daybook.app', password: 'secret123');

      expect(storage.value, 'jwt-ghilman-1');
      expect(container.read(authProvider).isAuthenticated, isTrue);
      expect(container.read(currentUserProvider).displayName, 'Ghilman Faza');
      expect(container.read(currentUserProvider).firstName, 'Ghilman');
    });

    test('wrong password throws ApiException and does not store token', () async {
      await expectLater(
        () => container
            .read(authProvider.notifier)
            .login(email: 'ghilman@daybook.app', password: 'wrong'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401)),
      );
      expect(storage.value, isNull);
      expect(container.read(authProvider).isAuthenticated, isFalse);
    });

    test('register stores token and authenticates new user', () async {
      await container.read(authProvider.notifier).register(
            displayName: 'Nadia Putri',
            username: 'nadia',
            email: 'nadia@daybook.app',
            password: 'password123',
          );

      expect(storage.value, 'jwt-new-user');
      expect(container.read(currentUserProvider).displayName, 'Nadia Putri');
    });

    test('restore validates stored token and deletes invalid token', () async {
      storage.value = 'jwt-ghilman-1';
      await container.read(authProvider.notifier).restore();
      expect(container.read(authProvider).isAuthenticated, isTrue);

      server.rejectToken = true;
      await container.read(authProvider.notifier).restore();
      expect(container.read(authProvider).isAuthenticated, isFalse);
      expect(storage.value, isNull);
    });

    test('logout clears state and removes token from storage', () async {
      await container
          .read(authProvider.notifier)
          .login(email: 'ghilman@daybook.app', password: 'secret123');
      await container.read(authProvider.notifier).logout();

      expect(storage.value, isNull);
      expect(container.read(authProvider).isAuthenticated, isFalse);
      expect(server.requests.last.path, '/api/auth/logout');
    });

    test('apiClientProvider attaches Bearer token and clears session on 401', () async {
      await container
          .read(authProvider.notifier)
          .login(email: 'ghilman@daybook.app', password: 'secret123');

      final dio = container.read(apiClientProvider)..httpClientAdapter = server;
      await dio.get<Map<String, dynamic>>('/api/protected');
      expect(server.requests.last.headers['Authorization'], 'Bearer jwt-ghilman-1');

      server.rejectToken = true;
      await expectLater(
        () => dio.get<Map<String, dynamic>>('/api/protected'),
        throwsA(isA<DioException>()),
      );

      expect(container.read(authProvider).isAuthenticated, isFalse);
      expect(container.read(authProvider).sessionExpired, isTrue);
      expect(storage.value, isNull);
    });
  });
}
