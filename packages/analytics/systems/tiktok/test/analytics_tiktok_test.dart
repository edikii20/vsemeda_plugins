import 'package:analytics/analytics.dart';
import 'package:analytics_tiktok/analytics_tiktok.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const env = {
    'ANDROID_PACKAGE_NAME': 'app',
    'TIKTOK_ANDROID_APP_ID': '1',
    'IOS_APP_ID': '2',
    'TIKTOK_IOS_APP_ID': '3',
  };

  test('запускается с идентификаторами приложения', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('tiktok_events_sdk'), (
          call,
        ) async {
          calls.add(call);
          return call.method == 'initialize' ? 'ok' : null;
        });
    final system = TikTokSystem(AnalyticsSetup(env: (name) => env[name]));
    expect(system.missingSettings, isEmpty);
    await system.start();
    final init = calls.singleWhere((call) => call.method == 'initialize');
    expect(init.arguments, containsPair('tiktokId', '1'));
  });

  test('без идентификаторов система не настроена', () {
    final system = TikTokSystem(
      AnalyticsSetup(env: (name) => name.startsWith('TIKTOK') ? '' : env[name]),
    );
    expect(system.missingSettings, [
      'TIKTOK_ANDROID_APP_ID',
      'TIKTOK_IOS_APP_ID',
    ]);
  });
}
