import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/cloud_account.dart';

/// Accounts live in Firebase unless the app is built with an API_URL. Then they
/// use that REST server instead.
const useRestServer = bool.hasEnvironment('API_URL');

/// Server base URL without hardcoding (PAB P14).
///
/// Override when running or building:
///   flutter run --dart-define=API_URL=https://api.example.com
const apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

/// Standard HTTP request timeout (PAB P07 / P14).
const apiTimeout = Duration(seconds: 10);

/// Release builds only talk to HTTPS servers, so passwords and tokens are never
/// sent in the clear. Debug and profile builds may use a local HTTP server.
bool isServerAllowed(String url, {bool release = kReleaseMode}) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty) return false;
  return uri.isScheme('https') || (!release && uri.isScheme('http'));
}

/// Whether accounts can be used in this build.
final accountsAvailableProvider = Provider<bool>(
  (ref) => ref.watch(cloudAccountProvider) != null || isServerAllowed(ref.watch(apiBaseUrlProvider)),
);

/// Provides the active server base URL (overrideable in tests).
final apiBaseUrlProvider = Provider<String>((ref) => apiUrl);
