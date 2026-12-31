import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/profile.dart';
import '../data/profile_repository.dart';

/// Handles refreshing and updating the active user's profile.
class ProfileController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  /// Reloads the user's profile from the repository. Returns an error message or null.
  Future<String?> refresh() async {
    state = const AsyncLoading();
    try {
      final latest = await ref.read(profileRepositoryProvider).fetchProfile();
      if (!ref.mounted) return null;
      _apply(latest);
      state = const AsyncData(null);
      return null;
    } on ApiException catch (e, st) {
      if (ref.mounted) state = AsyncError(e, st);
      return e.message;
    } catch (e, st) {
      if (ref.mounted) state = AsyncError(e, st);
      return "Couldn't refresh your profile. Try again.";
    }
  }

  /// Persists profile edits via [ProfileRepository]. Returns an error message or null.
  Future<String?> save(UserProfile updated) async {
    state = const AsyncLoading();
    try {
      final saved = await ref.read(profileRepositoryProvider).updateProfile(updated);
      if (!ref.mounted) return null;
      _apply(saved);
      state = const AsyncData(null);
      return null;
    } on ApiException catch (e, st) {
      if (ref.mounted) state = AsyncError(e, st);
      return e.message;
    } catch (e, st) {
      if (ref.mounted) state = AsyncError(e, st);
      return "Couldn't save your profile. Check your connection.";
    }
  }

  void _apply(UserProfile user) {
    if (ref.read(authProvider).isAuthenticated) {
      ref.read(authProvider.notifier).updateUser(user);
    } else {
      ref.read(deviceProfileProvider.notifier).set(user);
    }
  }
}

final profileControllerProvider = NotifierProvider<ProfileController, AsyncValue<void>>(
  ProfileController.new,
);
