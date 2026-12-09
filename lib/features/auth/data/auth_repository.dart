import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/api_exception.dart';
import '../../profile/data/profile.dart';

/// Authenticated session returned by login or registration.
class AuthSession {
  const AuthSession({required this.token, required this.user});

  final String token;
  final UserProfile user;
}

/// Authentication endpoints contract.
abstract interface class AuthRepository {
  Future<AuthSession> login({required String email, required String password});

  Future<AuthSession> register({
    required String displayName,
    required String username,
    required String email,
    required String password,
  });

  /// Verifies [token] with the server and returns the active user, or null if invalid.
  Future<UserProfile?> me(String token);

  /// Invalidates [token] on the server (best-effort; local logout still proceeds on error).
  Future<void> logout(String token);
}

/// REST implementation using [Dio] against [apiUrl].
class RemoteAuthRepository implements AuthRepository {
  RemoteAuthRepository({
    String baseUrl = apiUrl,
    Dio? dio,
  })  : _baseUrl = baseUrl,
        _dio = dio ?? createApiDio(baseUrl: baseUrl);

  final String _baseUrl;
  final Dio _dio;

  AuthSession _parseSession(Object? raw) {
    final root = (raw as Map).cast<String, dynamic>();
    final data = (root['data'] is Map) ? (root['data'] as Map).cast<String, dynamic>() : root;
    final token = (data['token'] ?? data['access_token']) as String?;
    final rawUser = data['user'] ?? data['pengguna'];
    if (token == null || token.isEmpty || rawUser is! Map) {
      throw const ApiException('Invalid response from authentication server.');
    }
    return AuthSession(
      token: token,
      user: UserProfile.fromJson(rawUser.cast<String, dynamic>()),
    );
  }

  UserProfile _parseUser(Object? raw) {
    final root = (raw as Map).cast<String, dynamic>();
    final data = (root['data'] is Map) ? (root['data'] as Map).cast<String, dynamic>() : root;
    final rawUser = (data['user'] ?? data['pengguna'] ?? data) as Map;
    return UserProfile.fromJson(rawUser.cast<String, dynamic>());
  }

  @override
  Future<AuthSession> login({required String email, required String password}) async {
    try {
      final res = await _dio.post<Object?>(
        '/api/auth/login',
        data: {'email': email, 'password': password},
      );
      return _parseSession(res.data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e, baseUrl: _baseUrl);
    }
  }

  @override
  Future<AuthSession> register({
    required String displayName,
    required String username,
    required String email,
    required String password,
  }) async {
    try {
      final res = await _dio.post<Object?>(
        '/api/auth/register',
        data: {
          'displayName': displayName,
          'username': username,
          'email': email,
          'password': password,
        },
      );
      return _parseSession(res.data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e, baseUrl: _baseUrl);
    }
  }

  @override
  Future<UserProfile?> me(String token) async {
    try {
      final res = await _dio.get<Object?>(
        '/api/auth/me',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return _parseUser(res.data);
    } on DioException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> logout(String token) async {
    try {
      await _dio.post<Object?>(
        '/api/auth/logout',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    } catch (_) {
      // Local logout still succeeds even if the server cannot be reached.
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => RemoteAuthRepository(baseUrl: ref.watch(apiBaseUrlProvider)),
);
