# smart_captcha

Yandex SmartCaptcha для приложений Flutter на Android, iOS и Huawei. Проверка невидимая: задание открывается поверх экрана, только если его потребовал Яндекс.

Пакет не знает о вашем сервере, сетевом слое и управлении состоянием. Публичный ключ передаёт приложение, токен оно же отправляет на сервер.

## Подключение

```yaml
smart_captcha:
  git:
    url: https://github.com/edikii20/vsemeda_plugins.git
    path: packages/smart_captcha
    ref: smart_captcha-v1.0.0
```

Что изменилось в версиях, написано в [CHANGELOG](CHANGELOG.md).

## Использование

```dart
final captcha = SmartCaptcha(navigatorKey: navigatorKey);

final result = await captcha.check(siteKey: siteKey, language: 'ru');
switch (result) {
  case SmartCaptchaPassed(:final token):
    // Отправить токен на сервер. Он одноразовый и живёт 5 минут.
  case SmartCaptchaDismissed():
    // Человек закрыл задание или приложение отменило проверку.
  case SmartCaptchaNotLoaded():
    // Предложить попробовать ещё раз.
}
```

- `navigatorKey` — ключ навигатора приложения, в GetX это `Get.key`.
- `routeBuilder` — свой маршрут и оформление экрана с заданием. По умолчанию белый экран с крестиком. Закрытие маршрута любым способом — закрытие задания.
- `cancelled` — отмена снаружи. С Dio подходит `cancelToken.whenCancel`.
- `isTest: true` — показывать задание всегда. Только для отладки.
- `isChallengeShown` в `SmartCaptchaPassed` — человек решал задание. Одноразовые ключи, полученные до проверки, к этому времени могли истечь.

## Что нужно знать

- Используется готовая страница `https://smartcaptcha.cloud.yandex.ru/webview`. Капчу в Yandex Cloud создают с отключённой проверкой домена, а сервер при проверке токена получает `host = smartcaptcha.cloud.yandex.ru`.
- `SmartCaptchaNotLoaded` — ошибка страницы или скрипта, гибель процесса WebView либо 15 секунд без токена и без задания.
- При невидимой проверке блок Яндекса с уведомлением не виден. [Об обработке данных](https://yandex.cloud/ru/docs/smartcaptcha/concepts/invisible-captcha) приложение сообщает само, например в политике конфиденциальности.

## Проверка

```bash
flutter test
```
