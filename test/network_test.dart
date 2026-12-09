import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tubespab/core/network/api_client.dart';
import 'package:tubespab/core/network/api_config.dart';
import 'package:tubespab/core/network/api_exception.dart';

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? body,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('api_config', () {
    test('default API_URL targets Android emulator localhost', () {
      expect(apiUrl, 'http://10.0.2.2:8000');
      expect(apiTimeout, const Duration(seconds: 10));
    });
  });

  group('AuthTokenInterceptor', () {
    test('attaches Bearer token when signed in and skips when null', () async {
      String? token = 'secret-jwt';
      final adapter = _RecordingAdapter(
        (_) => ResponseBody.fromString(
          '{"ok":true}',
          200,
          headers: {Headers.contentTypeHeader: ['application/json']},
        ),
      );
      final dio = createApiDio(
        baseUrl: 'https://api.daybook.test',
        readToken: () => token,
        adapter: adapter,
      );

      await dio.get<Map<String, dynamic>>('/api/profile');
      expect(adapter.requests.last.headers['Authorization'], 'Bearer secret-jwt');

      token = null;
      await dio.get<Map<String, dynamic>>('/api/profile');
      expect(adapter.requests.last.headers['Authorization'], isNull);
    });

    test('triggers onUnauthorized when server responds with 401', () async {
      var unauthorizedCalls = 0;
      final adapter = _RecordingAdapter(
        (_) => ResponseBody.fromString(
          '{"error":"Token expired"}',
          401,
          headers: {Headers.contentTypeHeader: ['application/json']},
        ),
      );
      final dio = createApiDio(
        baseUrl: 'https://api.daybook.test',
        readToken: () => 'expired-token',
        onUnauthorized: () => unauthorizedCalls++,
        adapter: adapter,
      );

      await expectLater(
        () => dio.get<Map<String, dynamic>>('/api/profile'),
        throwsA(isA<DioException>()),
      );
      expect(unauthorizedCalls, 1);
    });
  });

  group('ApiException.fromDio', () {
    test('parses server error message and per-field errors', () {
      final req = RequestOptions(path: '/api/auth/register');
      final dioErr = DioException(
        requestOptions: req,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: req,
          statusCode: 422,
          data: {
            'error': 'Validation failed',
            'errors': {
              'email': ['Email already registered'],
              'password': 'Must be at least 8 characters',
            },
          },
        ),
      );

      final ex = ApiException.fromDio(dioErr);
      expect(ex.statusCode, 422);
      expect(ex.message, 'Validation failed');
      expect(ex.fieldErrors['email'], 'Email already registered');
      expect(ex.fieldErrors['password'], 'Must be at least 8 characters');
    });

    test('maps timeout and connection failures cleanly', () {
      final req = RequestOptions(path: '/api/auth/login');
      final timeoutErr = DioException(
        requestOptions: req,
        type: DioExceptionType.connectionTimeout,
      );
      expect(ApiException.fromDio(timeoutErr).message, contains('timed out'));

      final connErr = DioException(
        requestOptions: req,
        type: DioExceptionType.connectionError,
      );
      expect(
        ApiException.fromDio(connErr, baseUrl: 'http://10.0.2.2:8000').message,
        contains('http://10.0.2.2:8000'),
      );
    });
  });
}
