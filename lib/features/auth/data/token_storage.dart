import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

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

final tokenStorageProvider = Provider<TokenStorage>((ref) => const SecureTokenStorage());
