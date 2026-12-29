# webim

Чат поддержки [Webim](https://webim.ru) для приложений Flutter на Android, iOS и Huawei. Обёртка над официальными SDK: Android 3.41.0 и iOS 3.42.0.

Пакет не рисует интерфейс и не знает о вашем сервере. Имя аккаунта, данные входа и push-токен передаёт приложение.

## Подключение

```yaml
webim:
  git:
    url: https://github.com/edikii20/vsemeda_plugins.git
    path: packages/webim
    ref: webim-v1.0.0
```

В `ios/Podfile`, внутри `target 'Runner'`, нужна строка с iOS SDK: в общем каталоге CocoaPods нужной версии нет.

```ruby
pod 'WebimMobileSDK', :git => 'https://github.com/webim/webim-client-sdk-ios.git', :tag => '3.42.0'
```

Правила ProGuard для Android приходят вместе с пакетом. Что изменилось в версиях, написано в [CHANGELOG](CHANGELOG.md).

## Использование

```dart
final subscription = WebimChat.events.listen((event) {
  switch (event) {
    case WebimMessageAdded(:final message):
    case WebimMessageChanged(from: _, to: final message):
    case WebimMessageRemoved(:final message):
      // Обновить ленту. Сообщения сравниваем через isSameAs.
    case WebimChatCleared():
      // Очистить ленту.
  }
}, onError: (Object error) {});

await WebimChat.open(
  accountName: 'demo',
  location: 'mobile',
  visitorFields: visitorFields,
  pushToken: pushToken,
);
final messages = await WebimChat.lastMessages(limit: 20);

await WebimChat.sendText('Здравствуйте');
await WebimChat.close();
await subscription.cancel();
```

### Вход

`visitorFields` — [подписанный JSON](https://webim.ru/help/identification/). Подпись считает сервер, ключ в приложении хранить нельзя.

- Сервер отдаёт JSON целиком — передайте его без изменений.
- Сервер отдаёт только подпись — соберите JSON через `webimVisitorFields(hash: …, fields: {…})`. Если чего-то не хватает, функция вернёт null и чат откроется анонимно.

## Что нужно знать

- Открыт может быть один чат. Новый `open` закрывает предыдущий.
- Чат у оператора появляется после первого сообщения посетителя.
- Методы завершаются исключением `PlatformException`. Код `WebimChat.noSession` — чат не открыт.
- `sendFile` на Android ждёт конца загрузки и сообщает об ошибке исключением. На iOS он завершается сразу, а ошибка приходит в ленту: `attachment.state == WebimAttachmentState.failed`.
- Ссылки на файлы живут недолго, хранить их нельзя.
- В отладочной сборке SDK пишет подробный журнал с перепиской и данными входа. В релизе его нет.

## Проверка

```bash
flutter test
```

## Лицензия

[MIT](LICENSE). SDK Webim подключаются как зависимости под своими лицензиями: iOS — MIT, Android — Apache 2.0.
