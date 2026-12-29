/// Готовая страница Yandex SmartCaptcha для мобильных приложений и мост к ней.
/// Своя страница не подходит: сервер принимает токен только с этого хоста.
abstract final class SmartCaptchaPage {
  static const host = 'smartcaptcha.cloud.yandex.ru';
  static const handlerName = 'smartCaptcha';

  static Uri uri({
    required String siteKey,
    required String language,
    bool isTest = false,
  }) => Uri.https(host, '/webview', {
    'sitekey': siteKey,
    'invisible': 'true',
    'hl': language,
    if (isTest) 'test': 'true',
  });

  static bool isOwn(Uri uri) => uri.scheme == 'https' && uri.host == host;

  /// Страница сама вызывает методы `window.NativeClient`, если он есть.
  /// О сбоях капчи и незагруженном скрипте она молчит, поэтому следим за ними
  /// сами. Виджет появляется не сразу, до этого `subscribe` бросает исключение.
  static const bridgeScript =
      '''
(function () {
  function send(event, data) {
    window.flutter_inappwebview.callHandler('$handlerName', event, data || '');
  }
  window.NativeClient = {
    onGetToken: function (token) { send('token', token); },
    onChallengeVisible: function () { send('visible'); },
    onChallengeHidden: function () { send('hidden'); }
  };
  window.addEventListener('error', function (event) {
    var src = event.target && event.target.src;
    if (src && src.indexOf('/captcha.js') !== -1) send('error');
  }, true);
  var timer = setInterval(function () {
    try {
      ['network-error', 'javascript-error'].forEach(function (event) {
        window.smartCaptcha.subscribe(0, event, function () { send('error'); });
      });
      clearInterval(timer);
    } catch (e) {}
  }, 100);
})();
''';
}
