import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/cloud_account.dart';
import '../../../core/data/daybook_store.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/providers/auth_providers.dart';
import 'profile.dart';

/// Contract for fetching and updating the signed-in user's profile.
abstract interface class ProfileRepository {
  Future<UserProfile> fetchProfile();
  Future<UserProfile> updateProfile(UserProfile profile);
}

/// REST implementation using the shared authenticated [Dio] client (`GET/PATCH /api/profile`).
class RemoteProfileRepository implements ProfileRepository {
  RemoteProfileRepository({
    required this.dio,
    this.baseUrl = apiUrl,
  });

  final Dio dio;
  final String baseUrl;

  UserProfile _parse(Object? raw) {
    final root = (raw as Map).cast<String, dynamic>();
    final data = (root['data'] is Map) ? (root['data'] as Map).cast<String, dynamic>() : root;
    final userMap = (data['user'] ?? data['profile'] ?? data) as Map;
    return UserProfile.fromJson(userMap.cast<String, dynamic>());
  }

  @override
  Future<UserProfile> fetchProfile() async {
    try {
      final res = await dio.get<Object?>('/api/profile');
      return _parse(res.data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e, baseUrl: baseUrl);
    }
  }

  @override
  Future<UserProfile> updateProfile(UserProfile profile) async {
    try {
      final res = await dio.patch<Object?>(
        '/api/profile',
        data: {
          'displayName': profile.displayName,
          'timezone': profile.timezone,
          'checkInReminder': profile.checkInReminder,
        },
      );
      return _parse(res.data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e, baseUrl: baseUrl);
    }
  }
}

/// Offline in-memory profile repository used in demo mode.
class DemoProfileRepository implements ProfileRepository {
  DemoProfileRepository([UserProfile initial = sampleUserProfile]) : _current = initial;

  UserProfile _current;

  @override
  Future<UserProfile> fetchProfile() async => _current;

  @override
  Future<UserProfile> updateProfile(UserProfile profile) async {
    _current = profile;
    return _current;
  }
}

/// Name and reminder of someone without an account, saved on the phone.
class LocalProfileRepository extends DemoProfileRepository {
  LocalProfileRepository(this._store, super.initial);

  final DaybookStore _store;

  @override
  Future<UserProfile> updateProfile(UserProfile profile) async {
    await _store.setProfile(name: profile.displayName, reminder: profile.checkInReminder);
    return super.updateProfile(profile);
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  final isSignedIn = ref.watch(authProvider.select((s) => s.isAuthenticated));
  if (!isSignedIn) {
    final store = ref.watch(daybookStoreProvider);
    final current = ref.read(deviceProfileProvider);
    return store == null ? DemoProfileRepository(current) : LocalProfileRepository(store, current);
  }
  final cloud = ref.watch(cloudAccountProvider);
  if (cloud != null) return cloud;
  return RemoteProfileRepository(
    dio: ref.watch(apiClientProvider),
    baseUrl: ref.watch(apiBaseUrlProvider),
  );
});
