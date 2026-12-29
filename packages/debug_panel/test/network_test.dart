import 'package:debug_panel/debug_panel.dart';
import 'package:debug_panel/src/infrastructure/debug_network_faults.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  late StubAdapter adapter;
  late Dio dio;

  setUp(() {
    DebugPanel.configure(TestHost());
    adapter = StubAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://example.com/'))
      ..httpClientAdapter = adapter
      ..interceptors.addAll([
        DebugNetworkInterceptor(),
        DebugNetworkFaultInterceptor(),
      ]);
  });

  tearDown(() {
    DebugNetworkFaults.reset();
    DebugBuffers.network.clear();
    DebugPanelGate.host = null;
  });

  test('запрос и ответ записываются одной записью', () async {
    await dio.get<Object?>(
      'items',
      queryParameters: {'page': 1},
      options: Options(extra: {DebugNetworkInterceptor.labelKey: 'Список'}),
    );
    final entry = DebugBuffers.network.value.single;
    expect(entry.url, 'https://example.com/items');
    expect(entry.queryParams, {'page': 1});
    expect(entry.label, 'Список');
    expect(entry.statusCode, 200);
    expect(entry.responseBody, {'ok': true});
    expect(entry.isPending, isFalse);
    expect(entry.isError, isFalse);
  });

  test('с выключенной панелью запрос проходит и не записывается', () async {
    DebugPanel.configure(TestHost(enabled: false));
    DebugNetworkFaults.setFault(DebugNetworkFault.http500);
    final response = await dio.get<Object?>('items');
    expect(response.statusCode, 200);
    expect(DebugBuffers.network.value, isEmpty);
  });

  test('подменённая ошибка не доходит до сервера и видна в записи', () async {
    DebugNetworkFaults.setFault(DebugNetworkFault.http503);
    await expectLater(
      dio.get<Object?>('items'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          503,
        ),
      ),
    );
    expect(adapter.calls, 0);
    final entry = DebugBuffers.network.value.single;
    expect(entry.fault, 'HTTP 503');
    expect(entry.isError, isTrue);
  });

  test('без сети приходит ошибка соединения', () async {
    DebugNetworkFaults.setFault(DebugNetworkFault.offline);
    await expectLater(
      dio.get<Object?>('items'),
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.connectionError,
        ),
      ),
    );
  });

  test('фильтр пропускает остальные адреса', () async {
    DebugNetworkFaults.setFault(DebugNetworkFault.http500);
    DebugNetworkFaults.setUrlFilter('Orders');
    expect((await dio.get<Object?>('items')).statusCode, 200);
    await expectLater(dio.get<Object?>('orders/1'), throwsA(anything));
    expect(DebugNetworkFaults.hits, 1);
  });
}
