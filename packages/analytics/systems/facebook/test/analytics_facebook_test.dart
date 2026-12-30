import 'dart:convert';

import 'package:analytics/analytics.dart';
import 'package:analytics_facebook/analytics_facebook.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('запускается и отмечает вход пользователя', () async {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_meta_appads_sdk'),
          (call) async {
            calls.add(call.method);
            return call.method == 'getFbAnonId'
                ? Uint8List.fromList([10, 2, ...utf8.encode('id')])
                : null;
          },
        );
    String? anonymousId;
    final system = FacebookSystem(
      AnalyticsSetup(
        env: (_) => null,
        onFacebookAnonymousId: (id) => anonymousId = id,
      ),
    );
    await system.start();
    await system.setUser('7');
    expect(anonymousId, 'id');
    expect(calls, [
      'getFbAnonId',
      'initSdk',
      'setAdvertiserIDCollectionEnabled',
      'logEvents',
    ]);
  });
}
