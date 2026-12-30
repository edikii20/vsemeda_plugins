import 'package:analytics/analytics.dart';
import 'package:analytics_appmetrica/analytics_appmetrica.dart';
import 'package:appmetrica_plugin/src/platform/pigeon/appmetrica_api_pigeon.dart'; // ignore: implementation_imports
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<(String, Object?)> calls;

  setUp(() {
    calls = [];
    TestDefaultBinaryMessengerBinding
        .instance
        .defaultBinaryMessenger
        .allMessagesHandler = (channel, _, message) async {
      calls.add((
        channel.split('.').last,
        message == null ? null : AppMetricaPigeon.codec.decodeMessage(message),
      ));
      return AppMetricaPigeon.codec.encodeMessage(<Object?>[null]);
    };
  });

  final system = AppMetricaSystem(
    AnalyticsSetup(
      env: (name) => const {'APPMETRICA_API_KEY': 'key'}[name],
      errorEnvironment: const {'mode': 'a'},
      startEvent: 'open',
    ),
  );

  test('без ключа система не настроена', () {
    expect(AppMetricaSystem(AnalyticsSetup(env: (_) => null)).missingSettings, [
      'APPMETRICA_API_KEY',
    ]);
  });

  test('запуск: активация, свойства ошибок, первое событие', () async {
    await system.start();
    await pumpEventQueue();
    final names = [for (final (name, _) in calls) name];
    expect(
      names,
      containsAllInOrder([
        'activate',
        'putErrorEnvironmentValue',
        'reportEvent',
      ]),
    );
    expect(calls.last.$2, ['open']);
  });

  test('событие без параметров и с параметрами', () async {
    await system.send('a', const {});
    await system.send('b', const {'x': 1, 'y': null});
    expect(
      [for (final (name, _) in calls) name],
      ['reportEvent', 'reportEventWithJson'],
    );
    expect(calls.last.$2, ['b', '{"x":1,"y":null}']);
  });

  test('источник установки: сами данные AppsFlyer, без обёртки', () async {
    await system.reportAttribution('appsflyer', const {'media_source': 'ads'});
    expect(calls.single.$1, 'reportExternalAttribution');
    final [attribution as ExternalAttributionPigeon] =
        calls.single.$2! as List<Object?>;
    expect(attribution.source, 'appsflyer');
    expect(attribution.data, {'media_source': 'ads'});
    expect(
      () => system.reportAttribution('другая', const {}),
      throwsUnsupportedError,
    );
  });

  test('электронная коммерция', () async {
    const product = CommerceProduct(
      id: '1',
      name: 'Суп',
      price: '10.50',
      currency: 'RUB',
      promocodes: ['SALE'],
    );
    const item = CommerceItem(product: product, quantity: '2', total: '21');
    const screen = CommerceScreen(name: 'home', payload: {'full': 'true'});
    for (final event in const [
      screen,
      CommerceProductView(product: product, screen: screen),
      CommerceCartAdd(item),
      CommerceCartRemove(item),
      CommercePurchase(orderId: '7', items: [item]),
    ]) {
      await system.reportCommerce(event);
    }
    final events = [
      for (final (_, arguments) in calls)
        (arguments! as List<Object?>).single! as ECommerceEventPigeon,
    ];
    expect(
      [for (final event in events) event.eventType],
      [
        'show_screen_event',
        'show_product_details_event',
        'add_cart_item_event',
        'remove_cart_item_event',
        'purchase_event',
      ],
    );
    final sold = events.last.order!.items.single!;
    expect(events.last.order!.identifier, '7');
    expect(sold.quantity, '2');
    expect(sold.revenue.fiat.amount, '21');
    expect(sold.product.actualPrice!.fiat.amount, '10.5');
    expect(sold.product.promocodes, ['SALE']);
  });
}
