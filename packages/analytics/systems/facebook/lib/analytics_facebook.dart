import 'package:analytics/analytics.dart';
import 'package:flutter_meta_appads_sdk/flutter_meta_appads_sdk.dart';

/// Facebook App Events. Из событий отправляет только вход пользователя:
/// остальное SDK собирает сам.
class FacebookSystem extends AnalyticsSystem implements TracksUser {
  FacebookSystem(this._setup);

  static const systemId = 'facebook';

  final AnalyticsSetup _setup;
  final _sdk = FlutterMetaAppAdsSdk();

  @override
  String get id => systemId;

  @override
  String get label => 'Facebook';

  @override
  Future<void> start() async {
    _setup.onFacebookAnonymousId?.call(await _sdk.getFbAnonId());
    await _sdk.initSdk();
    await _sdk.setAdvertiserIDCollectionEnabled(isEnabled: true);
  }

  @override
  Future<void> setUser(String id) => _sdk.logEvents(
    FBLogEventCommand(
      eventName: 'fb_mobile_complete_registration',
      eventParameters: {'fb_registration_method': 'login'},
    ),
  );
}
