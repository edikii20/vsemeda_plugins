import 'package:analytics/analytics.dart';
import 'package:tiktok_events_sdk/tiktok_events_sdk.dart';

/// TikTok Events. Только запускает SDK: установки и запуски он считает сам.
///
/// Настройки: `ANDROID_PACKAGE_NAME`, `TIKTOK_ANDROID_APP_ID`, `IOS_APP_ID`,
/// `TIKTOK_IOS_APP_ID`.
class TikTokSystem extends AnalyticsSystem {
  TikTokSystem(AnalyticsSetup setup)
    : _settings = {for (final name in _names) name: setup.env(name) ?? ''};

  static const systemId = 'tiktok';

  static const _androidAppId = 'ANDROID_PACKAGE_NAME';
  static const _androidTikTokId = 'TIKTOK_ANDROID_APP_ID';
  static const _iosAppId = 'IOS_APP_ID';
  static const _iosTikTokId = 'TIKTOK_IOS_APP_ID';
  static const _names = [
    _androidAppId,
    _androidTikTokId,
    _iosAppId,
    _iosTikTokId,
  ];

  final Map<String, String> _settings;

  @override
  String get id => systemId;

  @override
  String get label => 'TikTok';

  @override
  List<String> get missingSettings => [
    for (final MapEntry(:key, :value) in _settings.entries)
      if (value.isEmpty) key,
  ];

  @override
  Future<void> start() => TikTokEventsSdk.initSdk(
    androidAppId: _settings[_androidAppId]!,
    tikTokAndroidId: _settings[_androidTikTokId]!,
    iosAppId: _settings[_iosAppId]!,
    tiktokIosId: _settings[_iosTikTokId]!,
    isDebugMode: false,
    logLevel: TikTokLogLevel.none,
    androidOptions: const TikTokAndroidOptions(),
    iosOptions: const TikTokIosOptions(
      disablePaymentTracking: true,
      displayAtt: false,
      disableAppTrackingDialog: true,
    ),
  );
}
