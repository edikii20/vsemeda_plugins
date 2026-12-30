import 'package:analytics/analytics.dart';
import 'package:analytics_mindbox/analytics_mindbox.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  MindboxSystem system(Map<String, String> env) =>
      MindboxSystem(AnalyticsSetup(env: (name) => env[name]));
  const env = {
    'MINDBOX_DOMAIN': 'd',
    'MINDBOX_ENDPOINT_IOS': 'i',
    'MINDBOX_ENDPOINT_ANDROID': 'a',
  };

  test('без домена система не настроена', () {
    expect(system({...env, 'MINDBOX_DOMAIN': ''}).missingSettings, [
      'MINDBOX_DOMAIN',
    ]);
  });

  test('запускается и отправляет операции', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('mindbox.cloud/flutter-sdk'),
          (call) async {
            calls.add(call);
            return call.method == 'getDeviceUUID' ? 'uuid' : null;
          },
        );
    final mindbox = system(env);
    await mindbox.start();
    await mindbox.send('View', const {'id': 1});
    await pumpEventQueue();
    final init = calls.singleWhere((call) => call.method == 'init');
    expect(init.arguments, containsPair('shouldCreateCustomer', false));
    expect(
      calls
          .singleWhere((call) => call.method == 'executeAsyncOperation')
          .arguments,
      ['View', '{"id":1}'],
    );
  });
}
