import 'dart:async';

import 'package:analytics/analytics.dart';
import 'package:flutter/widgets.dart';
import 'package:mindbox/mindbox.dart';

/// Событие для Mindbox — это операция: имя заводят в личном кабинете, а параметры
/// становятся её телом.
///
/// Настройки: `MINDBOX_DOMAIN`, `MINDBOX_ENDPOINT_IOS`,
/// `MINDBOX_ENDPOINT_ANDROID`.
class MindboxSystem extends AnalyticsSystem
    implements SendsEvents, TracksPushPermission {
  MindboxSystem(this._setup)
    : _domain = _setup.env('MINDBOX_DOMAIN'),
      _endpointIos = _setup.env('MINDBOX_ENDPOINT_IOS'),
      _endpointAndroid = _setup.env('MINDBOX_ENDPOINT_ANDROID');

  static const systemId = 'mindbox';

  final AnalyticsSetup _setup;
  final String? _domain;
  final String? _endpointIos;
  final String? _endpointAndroid;

  @override
  String get id => systemId;

  @override
  String get label => 'Mindbox';

  @override
  List<String> get missingSettings => [
    if (_domain?.isNotEmpty != true) 'MINDBOX_DOMAIN',
    if (_endpointIos?.isNotEmpty != true) 'MINDBOX_ENDPOINT_IOS',
    if (_endpointAndroid?.isNotEmpty != true) 'MINDBOX_ENDPOINT_ANDROID',
  ];

  @override
  Future<void> start() async {
    Mindbox.instance.init(
      configuration: Configuration(
        domain: _domain!,
        endpointIos: _endpointIos!,
        endpointAndroid: _endpointAndroid!,
        shouldCreateCustomer: _setup.isMindboxCustomerCreated,
        subscribeCustomerIfCreated: _setup.isMindboxCustomerCreated,
      ),
    );
    Mindbox.instance.getDeviceUUID(
      (uuid) => debugPrint('Mindbox UUID = $uuid'),
    );
    if (_setup.onPushLink case final handler?) {
      Mindbox.instance.onPushClickReceived(
        (link, _) =>
            WidgetsBinding.instance.addPostFrameCallback((_) => handler(link)),
      );
    }
  }

  @override
  Future<void> send(String name, AnalyticsParams params) async => Mindbox
      .instance
      .executeAsyncOperation(operationSystemName: name, operationBody: params);

  @override
  Future<void> refreshPushPermission() async =>
      Mindbox.instance.refreshNotificationPermissionStatus();
}
