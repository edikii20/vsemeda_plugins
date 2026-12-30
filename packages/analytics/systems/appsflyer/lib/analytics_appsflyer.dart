import 'dart:async';

import 'package:analytics/analytics.dart';
import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

/// Настройки: `APPSFLYER_KEY`, для iOS ещё `IOS_APP_ID`.
class AppsFlyerSystem extends AnalyticsSystem
    implements SendsEvents, TracksUser {
  AppsFlyerSystem(this._setup, {this.attWaitSeconds = 15})
    : _devKey = _setup.env('APPSFLYER_KEY'),
      _iosAppId = _setup.env('IOS_APP_ID');

  static const systemId = 'appsflyer';

  final AnalyticsSetup _setup;
  final String? _devKey;
  final String? _iosAppId;

  /// Сколько iOS ждёт ответа на запрос отслеживания.
  final double attWaitSeconds;

  AppsflyerSdk? _sdk;
  bool _isStartRequested = false;

  static bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  String get id => systemId;

  @override
  String get label => 'AppsFlyer';

  @override
  List<String> get missingSettings => [
    if (_devKey?.isNotEmpty != true) 'APPSFLYER_KEY',
    if (_isIos && _iosAppId?.isNotEmpty != true) 'IOS_APP_ID',
  ];

  @override
  Future<void> start() async {
    final sdk = AppsflyerSdk(
      AppsFlyerOptions(
        afDevKey: _devKey!,
        appId: _isIos ? _iosAppId! : '',
        timeToWaitForATTUserAuthorization: attWaitSeconds,
        manualStart: true,
      ),
    );
    if (_isStartRequested) {
      // Прошлый запуск остался без ответа. Второй раз плагин его не выполнит,
      // а события SDK принимает и так.
      _sdk = sdk;
      return;
    }
    // Данные приходят при каждом запуске, а не только после установки.
    if (_setup.onAttribution case final handler?) {
      sdk.onInstallConversionData((dynamic response) {
        if (response case {
          'status': 'success',
          'payload': final Map<Object?, Object?> data,
        }) {
          handler(systemId, data.cast<String, Object?>());
        }
      });
    }
    await sdk.initSdk(
      registerConversionDataCallback: true,
      registerOnAppOpenAttributionCallback: true,
      registerOnDeepLinkingCallback: true,
    );
    _setup.onAppsFlyerUid?.call(await sdk.getAppsFlyerUID());

    // Без сети SDK сообщает об ошибке, но уже запущен: события он хранит у себя
    // и отправит позже.
    final started = Completer<void>();
    _isStartRequested = true;
    sdk.startSDK(
      onSuccess: started.complete,
      onError: (code, message) {
        debugPrint('AppsFlyer: запуск без ответа сервера ($code: $message)');
        started.complete();
      },
    );
    await started.future;
    _sdk = sdk;
  }

  @override
  Future<void> send(String name, AnalyticsParams params) async =>
      _sdk?.logEvent(name, params);

  @override
  Future<void> setUser(String id) async => _sdk?.setCustomerUserId(id);
}
