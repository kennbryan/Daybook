import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Server base URL without hardcoding (PAB P14).
///
/// Override when running or building:
///   flutter run --dart-define=API_URL=https://api.example.com
const apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

/// Optional flag to redirect unauthenticated users straight to `/login`.
///
/// Example for end-to-end auth demo:
///   flutter run --dart-define=API_URL=http://10.0.2.2:8000 --dart-define=REQUIRE_AUTH=true
const requireAuthByDefault = bool.fromEnvironment(
  'REQUIRE_AUTH',
  defaultValue: false,
);

/// Standard HTTP request timeout (PAB P07 / P14).
const apiTimeout = Duration(seconds: 10);

/// Provides the active server base URL (overrideable in tests).
final apiBaseUrlProvider = Provider<String>((ref) => apiUrl);
