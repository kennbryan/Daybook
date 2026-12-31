import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/auth_providers.dart';
import '../utils/dates.dart';
import '../utils/format.dart';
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

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        if (isServerAllowed('${options.uri}')) return handler.next(options);
        handler.reject(DioException(requestOptions: options, error: 'Refused: not an HTTPS server'));
      },
    ),
  );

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
  final dio = createApiDio(
    baseUrl: baseUrl,
    readToken: () => ref.read(authProvider).token,
    onUnauthorized: () => ref.read(authProvider.notifier).handleUnauthorized(),
  );
  // The server counts streaks by the user's calendar day, not its own.
  dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
    options.headers['X-Local-Date'] = dayKey(ref.read(todayProvider));
    handler.next(options);
  }));
  return dio;
});
