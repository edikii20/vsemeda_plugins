# analytics

Аналитика для приложений Flutter: одно место отправки, сколько угодно систем. Ядро ничего не знает о конкретных SDK. Каждая система лежит в отдельном пакете, поэтому в сборку попадают только те SDK, которые приложение подключило.

| Пакет | Папка | Что принимает | Настройки |
|---|---|---|---|
| `analytics` | `packages/analytics` | Ядро: очередь, повторы, выбор получателей | — |
| `analytics_appmetrica` | `…/systems/appmetrica` | События, e-commerce, пользователь, профиль, ошибки, открытие по ссылке, источник установки из AppsFlyer | `APPMETRICA_API_KEY` |
| `analytics_appsflyer` | `…/systems/appsflyer` | События, пользователь | `APPSFLYER_KEY`, `IOS_APP_ID` |
| `analytics_mindbox` | `…/systems/mindbox` | Операции, разрешение на пуши | `MINDBOX_DOMAIN`, `MINDBOX_ENDPOINT_IOS`, `MINDBOX_ENDPOINT_ANDROID` |
| `analytics_facebook` | `…/systems/facebook` | Вход пользователя; остальное SDK собирает сам | — |
| `analytics_tiktok` | `…/systems/tiktok` | Только запуск: SDK сам считает установки и сессии | `ANDROID_PACKAGE_NAME`, `TIKTOK_ANDROID_APP_ID`, `IOS_APP_ID`, `TIKTOK_IOS_APP_ID` |
| `analytics_testing` | `…/testing` | Для тестов: записывает всё, что ушло в SDK, и сверяет с эталоном | — |

Система без настроек не запускается и событий не получает, остальные работают как обычно.

## Подключение

Ядро и каждая нужная система подключаются отдельно, с одним и тем же `ref`:

```yaml
analytics:
  git:
    url: https://github.com/edikii20/vsemeda_plugins.git
    path: packages/analytics
    ref: analytics-v1.0.0
analytics_appmetrica:
  git:
    url: https://github.com/edikii20/vsemeda_plugins.git
    path: packages/analytics/systems/appmetrica
    ref: analytics-v1.0.0
```

Если у брендов разный набор систем, `pubspec.yaml` и список систем собирают под бренд до сборки. Зависимость, отключённая условием в коде, всё равно попадёт в приложение.

## Использование

```dart
final setup = AnalyticsSetup(
  env: dotenv.maybeGet,
  startEvent: 'open_application',
  onPushLink: openLink,
);
final hub = AnalyticsHub(
  [AppMetricaSystem(setup), AppsFlyerSystem(setup)],
  onError: (systemId, error, stackTrace) => log('$systemId: $error'),
  onSent: (record) => log('${record.name} → ${record.targets}'),
);

unawaited(hub.start());

hub.send('login', {'method': 'phone'}, to: {'appmetrica'});
hub.setUser('42');
```

- `AnalyticsSetup` — всё, что приложение даёт системам: ключи, настройки и обработчики. Каждая система берёт только своё.
- Запуск не ждут. События до него копятся в очереди и уходят по порядку, когда система готова.
- Если система не запустилась, ядро повторит попытку. Когда попытки кончились, `start()` начинает заново: его удобно вызывать при появлении сети.
- Медленная или сломанная система не задерживает остальные. Ошибки приходят в `onError` и не доходят до приложения.
- `onSent` сообщает, что отправлено и кому: удобно показывать в дебаг-панели.
- Получатель из `to`, которого нет в сборке, пропускается: одно и то же событие можно описать для всех брендов сразу.
- `start(only: {'appmetrica'})` запускает часть систем раньше остальных, например до запроса на отслеживание.

## Источник установки

AppsFlyer определяет, откуда пришла установка, а AppMetrica умеет показать это в своих отчётах. Свяжите их в `AnalyticsSetup`:

```dart
onAttribution: (source, data) => hub.reportAttribution(source, data),
```

## Mindbox

Событие для Mindbox — это операция: имя заведено в личном кабинете, параметры становятся её телом.

```dart
hub.send('Paid', {'order': {'id': '1'}}, to: {'mindbox'});
```

## Электронная коммерция

```dart
hub.reportCommerce(
  CommercePurchase(
    orderId: '7',
    items: [
      CommerceItem(
        product: CommerceProduct(
          id: '1', name: 'Суп', price: '10.50', currency: 'RUB',
        ),
        quantity: '2',
        total: '21',
      ),
    ],
  ),
);
```

Есть ещё `CommerceScreen`, `CommerceProductView`, `CommerceCartAdd` и `CommerceCartRemove`.

## Тесты приложения

`analytics_testing` подключают в `dev_dependencies`:

```dart
final recorder = SdkRecorder()..attach(documentsPath: Directory.systemTemp.path);
await recorder.record('покупка', () => ShopAnalytics.logPurchase('7'));
recorder.expectMatches('test/analytics/golden.txt');
```

Если событие изменили намеренно, обновите эталон: `UPDATE_ANALYTICS=1 flutter test`.

## Новая версия

Ядро, системы и `testing` выходят одним тегом. Поднимите `version` во всех `pubspec.yaml` и `ref` ядра в `systems/*/pubspec.yaml`: тест `release_test.dart` проверит, что они совпадают.

## Своя система

Наследуйте `AnalyticsSystem` и добавьте интерфейсы того, что она умеет: `SendsEvents`, `TracksCommerce`, `TracksUser`, `TracksProfile`, `TracksErrors`, `TracksAppOpens`, `TracksAttribution`, `TracksPushPermission`. Чего система не объявила, ядро в неё не отправит.

Что изменилось в версиях, написано в [CHANGELOG](CHANGELOG.md).
