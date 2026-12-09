import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_config.dart';
import '../../profile/data/profile.dart';
import '../data/auth_repository.dart';
import '../data/token_storage.dart';

enum AuthStatus { unauthenticated, authenticated }

/// Current authentication state shared across the app.
class AuthState {
  const AuthState({
    required this.status,
    this.token,
    this.user,
    this.sessionExpired = false,
  });

  const AuthState.unauthenticated({bool sessionExpired = false})
      : this(status: AuthStatus.unauthenticated, sessionExpired: sessionExpired);

  const AuthState.authenticated({required String token, required UserProfile user})
      : this(status: AuthStatus.authenticated, token: token, user: user);

  final AuthStatus status;
  final String? token;
  final UserProfile? user;

  /// True after an active session was rejected by the server with HTTP 401.
  final bool sessionExpired;

  bool get isAuthenticated => status == AuthStatus.authenticated && token != null && user != null;
}

/// Optional pre-loaded auth state injected from `main()` after `restoreSession()`.
final initialAuthStateProvider = Provider<AuthState>((ref) => const AuthState.unauthenticated());

/// Controls whether unauthenticated users are automatically redirected to `/login`.
final requireAuthProvider = Provider<bool>((ref) => requireAuthByDefault);

/// Restores a previously saved token from [storage] and validates it via [repository].
/// Called once during app startup before `runApp`.
Future<AuthState> restoreAuthSession({
  required TokenStorage storage,
  required AuthRepository repository,
}) async {
  final token = await storage.read();
  if (token == null || token.isEmpty) {
    return const AuthState.unauthenticated();
  }
  final user = await repository.me(token);
  if (user == null) {
    await storage.delete();
    return const AuthState.unauthenticated();
  }
  return AuthState.authenticated(token: token, user: user);
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() => ref.watch(initialAuthStateProvider);

  /// Reads stored token from secure storage and verifies it with the server.
  Future<void> restore() async {
    final restored = await restoreAuthSession(
      storage: ref.read(tokenStorageProvider),
      repository: ref.read(authRepositoryProvider),
    );
    if (ref.mounted) state = restored;
  }

  /// Signs in and persists the Bearer token securely.
  Future<void> login({required String email, required String password}) async {
    final session = await ref.read(authRepositoryProvider).login(email: email, password: password);
    await ref.read(tokenStorageProvider).write(session.token);
    if (ref.mounted) {
      state = AuthState.authenticated(token: session.token, user: session.user);
    }
  }

  /// Registers a new account and persists the Bearer token securely.
  Future<void> register({
    required String displayName,
    required String username,
    required String email,
    required String password,
  }) async {
    final session = await ref.read(authRepositoryProvider).register(
          displayName: displayName,
          username: username,
          email: email,
          password: password,
        );
    await ref.read(tokenStorageProvider).write(session.token);
    if (ref.mounted) {
      state = AuthState.authenticated(token: session.token, user: session.user);
    }
  }

  /// Clears local session immediately, deletes the stored token, and notifies the server.
  Future<void> logout() async {
    final token = state.token;
    state = const AuthState.unauthenticated();
    await ref.read(tokenStorageProvider).delete();
    if (token != null && token.isNotEmpty) {
      await ref.read(authRepositoryProvider).logout(token);
    }
  }

  /// Called automatically by [AuthTokenInterceptor] when any API request returns HTTP 401.
  Future<void> handleUnauthorized() async {
    if (!state.isAuthenticated) return;
    state = const AuthState.unauthenticated(sessionExpired: true);
    await ref.read(tokenStorageProvider).delete();
  }

  /// Updates the signed-in user's profile in memory after a successful profile save.
  void updateUser(UserProfile user) {
    final token = state.token;
    if (!state.isAuthenticated || token == null) return;
    state = AuthState.authenticated(token: token, user: user);
  }
}

final authProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);
