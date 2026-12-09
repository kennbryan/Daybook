import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/auth_providers.dart';
import 'api_config.dart';

/// Attaches the current Bearer token to outgoing requests and notifies
/// the session controller whenever the server rejects a token with HTTP 401.
class AuthTokenInterceptor extends Interceptor {
  AuthTokenInterceptor({
    required this.readToken,
    required this.onUnauthorized,
  });

  final String? Function() readToken;
  final VoidCallback onUnauthorized;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = readToken();
    if (token != null && token.isNotEmpty && !options.headers.containsKey('Authorization')) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response?.statusCode == 401) {
      onUnauthorized();
    }
    handler.next(err);
  }
}

/// Builds a configured [Dio] instance for Daybook REST API calls.
///
/// Feature repositories (Habits, Check-in, Insights, Profile) share this client
/// so every request gets the configured [baseUrl], timeouts, JSON headers,
/// automatic `Authorization: Bearer <token>`, and `401` handling.
Dio createApiDio({
  String baseUrl = apiUrl,
  String? Function()? readToken,
  VoidCallback? onUnauthorized,
  HttpClientAdapter? adapter,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: apiTimeout,
      receiveTimeout: apiTimeout,
      sendTimeout: apiTimeout,
      responseType: ResponseType.json,
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ),
  );

  if (adapter != null) {
    dio.httpClientAdapter = adapter;
  }

  if (readToken != null || onUnauthorized != null) {
    dio.interceptors.add(
      AuthTokenInterceptor(
        readToken: readToken ?? () => null,
        onUnauthorized: onUnauthorized ?? () {},
      ),
    );
  }

  if (kDebugMode) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          debugPrint('[API] ${options.method} ${options.uri}');
          handler.next(options);
        },
        onError: (err, handler) {
          debugPrint('[API] ERROR ${err.response?.statusCode ?? err.type} ${err.requestOptions.uri}');
          handler.next(err);
        },
      ),
    );
  }

  return dio;
}

/// Shared authenticated [Dio] client for all Daybook feature repositories.
///
/// Automatically attaches `Authorization: Bearer <token>` from [authProvider]
/// and clears the session on HTTP `401 Unauthorized`.
final apiClientProvider = Provider<Dio>((ref) {
  final baseUrl = ref.watch(apiBaseUrlProvider);
  return createApiDio(
    baseUrl: baseUrl,
    readToken: () => ref.read(authProvider).token,
    onUnauthorized: () => ref.read(authProvider.notifier).handleUnauthorized(),
  );
});
