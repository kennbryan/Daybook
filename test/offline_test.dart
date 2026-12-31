import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tubespab/core/network/api_client.dart';
import 'package:tubespab/core/router/app_router.dart';
import 'package:tubespab/core/router/routes.dart';
import 'package:tubespab/core/network/api_config.dart';
import 'package:tubespab/features/auth/data/auth_repository.dart';
import 'package:tubespab/features/auth/data/token_storage.dart';
import 'package:tubespab/features/auth/providers/auth_providers.dart';
import 'helpers.dart';

class _Offline implements HttpClientAdapter {
  final seen = <String>[];
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<List<int>>? b, Future<void>? c) async {
    seen.add('${o.method} ${o.uri}');
    throw DioException.connectionError(requestOptions: o, reason: 'offline');
  }
  @override
  void close({bool force = false}) {}
}

void main() {
  test('offline start keeps the login token', () async {
    final storage = MemoryTokenStorage('valid-token');
    await restoreAuthSession(
      storage: storage,
      repository: RemoteAuthRepository(dio: createApiDio(adapter: _Offline())),
    );
    expect(storage.value, 'valid-token');
  });

  testWidgets('check-in without login can be saved', (tester) async {
    final a = _Offline();
    final c = await pumpDaybook(tester, overrides: [
      apiClientProvider.overrideWithValue(createApiDio(baseUrl: apiUrl, adapter: a)),
    ]);
    c.read(routerProvider).push(Routes.checkIn());
    await settle(tester);
    await tester.tap(find.text('Save check-in'));
    await settle(tester);
    expect(a.seen, isEmpty);
    expect(find.text('Checked in'), findsOneWidget);
  });
}
