import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/data/cloud_account.dart';
import 'core/data/daybook_store.dart';
import 'core/network/api_config.dart';
import 'core/service/firebase_account.dart';
import 'core/service/firestore_sync_service.dart';
import 'core/service/notification_service.dart';
import 'core/widgets/splash_gate.dart';
import 'features/auth/data/token_storage.dart';
import 'features/auth/providers/auth_providers.dart';

/// `flutter run --dart-define=DEMO=true` starts on sample data that is never saved.
const demoMode = bool.fromEnvironment('DEMO');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Only what the first screen needs is awaited here; none of it uses the network.
  final prefs = await SharedPreferences.getInstance();
  final store = demoMode ? null : await DaybookStore.open(prefs);
  final session = await loadSavedSession(storage: const SecureTokenStorage(), users: SessionUserCache(prefs));

  // The Firebase app is set up for Android only.
  final onAndroid = !demoMode && !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final container = ProviderContainer(
    overrides: [
      showSplashProvider.overrideWithValue(true),
      // Everyone signs in first, wherever accounts work.
      if (onAndroid || (useRestServer && !demoMode)) requireAuthProvider.overrideWithValue(true),
      sharedPreferencesProvider.overrideWithValue(prefs),
      daybookStoreProvider.overrideWithValue(store),
      initialAuthStateProvider.overrideWithValue(session),
      if (onAndroid) ...[
        reminderServiceProvider.overrideWithValue(NotificationService.instance),
        timerAlertsProvider.overrideWithValue(NotificationService.instance),
        if (useRestServer)
          journalBackupProvider.overrideWithValue(FirestoreSyncService())
        else
          cloudAccountProvider.overrideWithValue(FirebaseAccount()),
      ],
    ],
  );
  runApp(UncontrolledProviderScope(container: container, child: const DaybookApp()));

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(container.read(authProvider.notifier).revalidate());
  });
}
