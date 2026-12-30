import 'dart:async';
import 'dart:convert';

import 'package:analytics/analytics.dart';
import 'package:appmetrica_plugin/appmetrica_plugin.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';

/// Настройка: `APPMETRICA_API_KEY`.
class AppMetricaSystem extends AnalyticsSystem
    implements
        SendsEvents,
        TracksCommerce,
        TracksUser,
        TracksProfile,
        TracksErrors,
        TracksAppOpens,
        TracksAttribution {
  AppMetricaSystem(this._setup) : _apiKey = _setup.env('APPMETRICA_API_KEY');

  static const systemId = 'appmetrica';

  final AnalyticsSetup _setup;
  final String? _apiKey;

  @override
  String get id => systemId;

  @override
  String get label => 'AppMetrica';

  @override
  List<String> get missingSettings => [
    if (_apiKey?.isNotEmpty != true) 'APPMETRICA_API_KEY',
  ];

  @override
  Future<void> start() async {
    await AppMetrica.activate(
      AppMetricaConfig(
        _apiKey!,
        logs: false,
        locationTracking: true,
        sessionTimeout: 1800,
        anrMonitoring: true,
        anrMonitoringTimeout: 5,
        nativeCrashReporting: true,
        crashReporting: true,
        flutterCrashReporting: false,
      ),
    );
    for (final MapEntry(:key, :value) in _setup.errorEnvironment.entries) {
      unawaited(AppMetrica.putErrorEnvironmentValue(key, value));
    }
    if (_setup.startEvent case final name?) {
      unawaited(AppMetrica.reportEvent(name));
    }
    unawaited(_requestDeferredDeeplink());
  }

  Future<void> _requestDeferredDeeplink() async {
    // Ссылка, по которой установили приложение, есть только на Android.
    final handler = _setup.onDeferredLink;
    if (handler == null || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      handler(await AppMetrica.requestDeferredDeeplink());
    } on Object catch (_) {
      // Обычный ответ, если приложение установили не по ссылке.
    }
  }

  @override
  Future<void> send(String name, AnalyticsParams params) => params.isEmpty
      ? AppMetrica.reportEvent(name)
      : AppMetrica.reportEventWithJson(name, jsonEncode(params));

  @override
  Future<void> reportCommerce(CommerceEvent event) =>
      AppMetrica.reportECommerce(switch (event) {
        CommerceScreen() => AppMetricaECommerce.showScreenEvent(_screen(event)),
        CommerceProductView(:final product, :final screen) =>
          AppMetricaECommerce.showProductDetailsEvent(
            _product(product),
            AppMetricaECommerceReferrer(screen: _screen(screen)),
          ),
        CommerceCartAdd(:final item) => AppMetricaECommerce.addCartItemEvent(
          _item(item),
        ),
        CommerceCartRemove(:final item) =>
          AppMetricaECommerce.removeCartItemEvent(_item(item)),
        CommercePurchase(:final orderId, :final items) =>
          AppMetricaECommerce.purchaseEvent(
            AppMetricaECommerceOrder(
              identifier: orderId,
              items: [for (final item in items) _item(item)],
            ),
          ),
      });

  static AppMetricaECommerceScreen _screen(CommerceScreen screen) =>
      AppMetricaECommerceScreen(name: screen.name, payload: screen.payload);

  static AppMetricaECommerceProduct _product(CommerceProduct product) =>
      AppMetricaECommerceProduct(
        sku: product.id,
        name: product.name,
        actualPrice: _price(product.price, product.currency),
        payload: product.payload,
        promocodes: product.promocodes,
      );

  static AppMetricaECommerceCartItem _item(CommerceItem item) =>
      AppMetricaECommerceCartItem(
        product: _product(item.product),
        quantity: Decimal.parse(item.quantity),
        revenue: _price(item.total, item.product.currency),
      );

  static AppMetricaECommercePrice _price(String amount, String currency) =>
      AppMetricaECommercePrice(
        fiat: AppMetricaECommerceAmount(
          amount: Decimal.parse(amount),
          currency: currency,
        ),
      );

  @override
  Future<void> setUser(String id) => AppMetrica.setUserProfileID(id);

  @override
  Future<void> setProfile({String? city, DateTime? birthDate}) =>
      AppMetrica.reportUserProfile(
        AppMetricaUserProfile([
          if (city != null) AppMetricaStringAttribute.withValue('City', city),
          if (birthDate != null)
            AppMetricaBirthDateAttribute.withDate(birthDate),
        ]),
      );

  @override
  Future<void> reportError(
    FlutterErrorDetails details, {
    required bool isFatal,
  }) {
    final description = AppMetricaErrorDescription.fromFlutterErrorDetails(
      details,
    );
    return isFatal
        ? AppMetrica.reportUnhandledException(description)
        : AppMetrica.reportErrorWithGroup(
            'no_fatal_errors',
            message: details.toString(),
            errorDescription: description,
          );
  }

  @override
  Future<void> reportErrorGroup(
    String groupId, {
    required String message,
    StackTrace? stackTrace,
  }) => AppMetrica.reportErrorWithGroup(
    groupId,
    message: message,
    errorDescription: stackTrace == null
        ? null
        : AppMetricaErrorDescription(stackTrace),
  );

  @override
  Future<void> reportAppOpen(String deeplink) =>
      AppMetrica.reportAppOpen(deeplink);

  @override
  Future<void> reportAttribution(String source, AnalyticsParams data) =>
      switch (source) {
        'appsflyer' => AppMetrica.reportExternalAttribution(
          // Плагин сам достаёт данные из `payload`: так их отдаёт AppsFlyer.
          AppMetricaExternalAttribution.appsflyer({'payload': data}),
        ),
        _ => throw UnsupportedError('Неизвестный источник: $source'),
      };
}
