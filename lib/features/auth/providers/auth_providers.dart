import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/daybook_store.dart';
import '../../../core/network/api_exception.dart';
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

/// Optional pre-loaded auth state injected from `main()`, see [loadSavedSession].
final initialAuthStateProvider = Provider<AuthState>((ref) => const AuthState.unauthenticated());

/// Whether the app only opens after signing in. `main()` turns it on; demo mode
/// and platforms without accounts go straight to Today.
final requireAuthProvider = Provider<bool>((ref) => false);

/// The session from the last run, read from the device only. The server is asked
/// afterwards through [AuthController.revalidate], so startup never waits for it.
Future<AuthState> loadSavedSession({required TokenStorage storage, required SessionUserCache users}) async {
  final user = users.read();
  if (user == null) return const AuthState.unauthenticated();
  try {
    final token = await storage.read();
    if (token != null && token.isNotEmpty) return AuthState.authenticated(token: token, user: user);
  } catch (_) {
    // Unreadable secure storage, e.g. after moving to a new phone: sign in again.
  }
  return const AuthState.unauthenticated();
}

/// Restores a previously saved token from [storage] and validates it via [repository].
Future<AuthState> restoreAuthSession({
  required TokenStorage storage,
  required AuthRepository repository,
}) async {
  final String? token;
  final UserProfile? user;
  try {
    token = await storage.read();
    if (token == null || token.isEmpty) return const AuthState.unauthenticated();
    user = await repository.me(token);
  } catch (_) {
    // Offline or server error: keep the token so the next start can try again.
    return const AuthState.unauthenticated();
  }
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

  /// Checks the session from [loadSavedSession] with the server and picks up
  /// profile changes. Being offline changes nothing.
  Future<void> revalidate() async {
    final token = state.token;
    if (token == null) return;
    try {
      final user = await ref.read(authRepositoryProvider).me(token);
      if (!ref.mounted || state.token != token) return;
      if (user == null) {
        await handleUnauthorized();
      } else {
        updateUser(user);
      }
    } catch (_) {}
  }

  Future<void> _start(AuthSession session) async {
    try {
      await ref.read(tokenStorageProvider).write(session.token);
    } catch (_) {
      // Signed in for now; without a saved token the next start asks again.
    }
    if (!ref.mounted) return;
    ref.read(sessionUserCacheProvider).write(session.user);
    state = AuthState.authenticated(token: session.token, user: session.user);
  }

  Future<void> _forget() async {
    ref.read(sessionUserCacheProvider).clear();
    try {
      await ref.read(tokenStorageProvider).delete();
    } catch (_) {}
  }

  /// Signs in and persists the Bearer token securely.
  Future<void> login({required String email, required String password}) async {
    await _start(await ref.read(authRepositoryProvider).login(email: email, password: password));
  }

  /// Signs in with a new password, see [AuthRepository.resetPassword].
  Future<void> resetPassword({required String email, required String code, required String password}) async {
    await _start(
        await ref.read(authRepositoryProvider).resetPassword(email: email, code: code, password: password));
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
    await _start(session);
  }

  /// Clears local session immediately, deletes the stored token, and notifies the server.
  Future<void> logout() async {
    final token = state.token;
    final server = ref.read(authRepositoryProvider);
    state = const AuthState.unauthenticated();
    await _forget();
    if (token != null && token.isNotEmpty) {
      await server.logout(token);
    }
  }

  /// Deletes the account and its backup on the server, and its copy on this phone.
  /// Returns an error message, or null on success.
  Future<String?> deleteAccount(String password) async {
    final token = state.token;
    if (token == null) return null;
    try {
      await ref.read(authRepositoryProvider).deleteAccount(token, password: password);
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return "Couldn't delete your account. Try again.";
    }
    try {
      await ref.read(activeStoreProvider)?.clear();
    } catch (_) {}
    state = const AuthState.unauthenticated();
    await _forget();
    return null;
  }

  /// Called automatically by [AuthTokenInterceptor] when any API request returns HTTP 401.
  Future<void> handleUnauthorized() async {
    if (!state.isAuthenticated) return;
    state = const AuthState.unauthenticated(sessionExpired: true);
    await _forget();
  }

  /// Updates the signed-in user's profile in memory after a successful profile save.
  void updateUser(UserProfile user) {
    final token = state.token;
    if (!state.isAuthenticated || token == null) return;
    ref.read(sessionUserCacheProvider).write(user);
    state = AuthState.authenticated(token: token, user: user);
  }
}

final authProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);
