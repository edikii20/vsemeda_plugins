import 'package:flutter_test/flutter_test.dart';
import 'package:smart_captcha/src/smart_captcha_page.dart';

void main() {
  test('адрес невидимой проверки', () {
    final uri = SmartCaptchaPage.uri(siteKey: 'a&b', language: 'kk');
    expect(uri.scheme, 'https');
    expect(uri.host, 'smartcaptcha.cloud.yandex.ru');
    expect(uri.path, '/webview');
    expect(uri.queryParameters, {
      'sitekey': 'a&b',
      'invisible': 'true',
      'hl': 'kk',
    });
  });

  test('тестовое задание добавляет test=true', () {
    final uri = SmartCaptchaPage.uri(
      siteKey: 'site',
      language: 'ru',
      isTest: true,
    );
    expect(uri.queryParameters['test'], 'true');
  });

  test('внутри остаётся только страница капчи', () {
    bool isOwn(String url) => SmartCaptchaPage.isOwn(Uri.parse(url));
    expect(isOwn('https://smartcaptcha.cloud.yandex.ru/webview?a=1'), isTrue);
    expect(isOwn('http://smartcaptcha.cloud.yandex.ru/webview'), isFalse);
    expect(isOwn('https://yandex.ru/legal/smartcaptcha_notice/'), isFalse);
    expect(
      isOwn('https://smartcaptcha.cloud.yandex.ru.evil.com/webview'),
      isFalse,
    );
  });
}
