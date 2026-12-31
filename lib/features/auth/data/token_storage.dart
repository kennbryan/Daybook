import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/data/daybook_store.dart';
import '../../profile/data/profile.dart';

/// Contract for persisting the Bearer auth token securely (PAB P14).
abstract interface class TokenStorage {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> delete();
}

/// Encrypted token storage backed by Android Keystore / iOS Keychain.
/// Never store auth tokens in `shared_preferences`.
class SecureTokenStorage implements TokenStorage {
  const SecureTokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'daybook_auth_token';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _tokenKey);

  @override
  Future<void> write(String token) => _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> delete() => _storage.delete(key: _tokenKey);
}

/// In-memory token storage for unit and widget tests.
class MemoryTokenStorage implements TokenStorage {
  MemoryTokenStorage([this.value]);

  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String token) async => value = token;

  @override
  Future<void> delete() async => value = null;
}

/// The signed-in user's profile, kept next to the token so the app can open
/// signed in without waiting for the server.
class SessionUserCache {
  const SessionUserCache(this._prefs);

  static const _key = 'daybook.session_user';

  final SharedPreferences? _prefs;

  UserProfile? read() {
    try {
      final raw = _prefs?.getString(_key);
      return raw == null ? null : UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  void write(UserProfile user) => _prefs?.setString(_key, jsonEncode(user.toJson())).ignore();
  void clear() => _prefs?.remove(_key).ignore();
}

final sessionUserCacheProvider = Provider<SessionUserCache>(
  (ref) => SessionUserCache(ref.watch(sharedPreferencesProvider)),
);

final tokenStorageProvider = Provider<TokenStorage>((ref) => const SecureTokenStorage());
