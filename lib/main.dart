import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/network/api_config.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/data/token_storage.dart';
import 'features/auth/providers/auth_providers.dart';

import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Restore saved Bearer token from FlutterSecureStorage and validate with server (PAB P14).
  final restoredSession = await restoreAuthSession(
    storage: const SecureTokenStorage(),
    repository: RemoteAuthRepository(baseUrl: apiUrl),
  );

  runApp(
    ProviderScope(
      overrides: [
        initialAuthStateProvider.overrideWithValue(restoredSession),
      ],
      child: const DaybookApp(),
    ),
  );
}
