import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tubespab/core/network/api_client.dart';
import 'package:tubespab/core/network/api_config.dart';
import 'package:tubespab/features/auth/providers/auth_providers.dart';
import 'package:tubespab/features/profile/data/profile.dart';
import 'package:tubespab/features/profile/providers/profile_providers.dart';

class _FakeProfileAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  Map<String, dynamic> profileData = {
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
    requests.add(options);
    final headers = {Headers.contentTypeHeader: ['application/json']};

    if (options.path == '/api/profile' && options.method == 'GET') {
      return ResponseBody.fromString(jsonEncode({'user': profileData}), 200, headers: headers);
    }

    if (options.path == '/api/profile' && options.method == 'PATCH') {
      final patch = (options.data as Map).cast<String, dynamic>();
      profileData = {...profileData, ...patch};
      return ResponseBody.fromString(jsonEncode({'user': profileData}), 200, headers: headers);
    }

    return ResponseBody.fromString(jsonEncode({'error': 'Not found'}), 404, headers: headers);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('RemoteProfileRepository & ProfileController', () {
    test('GET and PATCH /api/profile update signed-in user state', () async {
      final adapter = _FakeProfileAdapter();
      final dio = createApiDio(
        baseUrl: 'https://api.daybook.test',
        readToken: () => 'jwt-1',
        adapter: adapter,
      );
      const initialUser = UserProfile(
        uid: 'u_ghilman',
        displayName: 'Ghilman',
        username: 'ghilman',
        email: 'ghilman@daybook.app',
      );
      final container = ProviderContainer(
        overrides: [
          apiBaseUrlProvider.overrideWithValue('https://api.daybook.test'),
          initialAuthStateProvider.overrideWithValue(
            const AuthState.authenticated(token: 'jwt-1', user: initialUser),
          ),
          apiClientProvider.overrideWithValue(dio),
        ],
      );
      addTearDown(container.dispose);

      // Refresh from server
      expect(await container.read(profileControllerProvider.notifier).refresh(), isNull);
      expect(container.read(currentUserProvider).displayName, 'Ghilman Faza');
      expect(adapter.requests.last.headers['Authorization'], 'Bearer jwt-1');

      // Update profile via PATCH
      final err = await container.read(profileControllerProvider.notifier).save(
            container.read(currentUserProvider).copyWith(
                  displayName: 'Ghilman Updated',
                  timezone: 'Asia/Makassar',
                  checkInReminder: '20:15',
                ),
          );
      expect(err, isNull);
      expect(adapter.requests.last.method, 'PATCH');
      expect(container.read(currentUserProvider).displayName, 'Ghilman Updated');
      expect(container.read(currentUserProvider).timezone, 'Asia/Makassar');
      expect(container.read(currentUserProvider).checkInReminder, '20:15');
    });

    test('demo mode saves edits locally via DemoProfileRepository', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final updated = container.read(currentUserProvider).copyWith(
            displayName: 'Raka Local',
            clearCheckInReminder: true,
          );
      expect(await container.read(profileControllerProvider.notifier).save(updated), isNull);
      expect(container.read(currentUserProvider).displayName, 'Raka Local');
      expect(container.read(currentUserProvider).checkInReminder, isNull);
    });
  });
}
