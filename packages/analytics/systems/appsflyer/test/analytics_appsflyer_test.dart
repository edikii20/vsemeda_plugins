import 'package:analytics/analytics.dart';
import 'package:analytics_appsflyer/analytics_appsflyer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Плагин хранит состояние в синглтоне, поэтому весь путь проверяется одним
/// тестом.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const api = MethodChannel('af-api'), callbacks = MethodChannel('callbacks');
  const codec = StandardMethodCodec();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<void> native(MethodChannel channel, MethodCall call) =>
      messenger.handlePlatformMessage(
        channel.name,
        codec.encodeMethodCall(call),
        (_) {},
      );

  test('без ключа система не настроена', () {
    expect(AppsFlyerSystem(AnalyticsSetup(env: (_) => '')).missingSettings, [
      'APPSFLYER_KEY',
    ]);
  });

  test('ошибка запуска не теряет события', () async {
    final calls = <MethodCall>[];
    messenger
      ..setMockMethodCallHandler(callbacks, (_) async => null)
      ..setMockMethodCallHandler(api, (call) async {
        calls.add(call);
        return call.method == 'getAppsFlyerUID' ? 'uid' : null;
      });
    String? uid;
    (String, AnalyticsParams)? conversion;
    final errors = <Object>[];
    final hub = AnalyticsHub(
      [
        AppsFlyerSystem(
          AnalyticsSetup(
            env: (name) => const {'APPSFLYER_KEY': 'key'}[name],
            onAppsFlyerUid: (value) => uid = value,
            onAttribution: (source, data) => conversion = (source, data),
          ),
        ),
      ],
      startTimeout: const Duration(milliseconds: 50),
      retryDelays: const [Duration(milliseconds: 1)],
      onError: (_, error, _) => errors.add(error),
    )..send('early', const {'n': 1, 'empty': null}, to: {'appsflyer'});

    // Первый запуск остаётся без ответа, второй отправляет накопленное.
    await hub.start();
    expect(errors, hasLength(1));
    hub.setUser('7');
    await pumpEventQueue();
    expect(uid, 'uid');
    expect(
      calls.where((call) => call.method == 'startSDKwithHandler'),
      hasLength(1),
    );
    expect(calls.singleWhere((call) => call.method == 'logEvent').arguments, {
      'eventName': 'early',
      'eventValues': {'n': 1, 'empty': null},
    });
    expect(calls.last.method, 'setCustomerUserId');

    Future<void> respond(String status) => native(
      callbacks,
      MethodCall(
        'callListener',
        '{"id":"onInstallConversionData","status":"$status",'
            r'"data":"{\"media_source\":\"ads\"}"}',
      ),
    );
    await respond('failure');
    expect(conversion, isNull);
    await respond('success');
    expect(conversion?.$1, 'appsflyer');
    expect(conversion?.$2, {'media_source': 'ads'});
  });
}
