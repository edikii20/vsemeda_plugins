import 'dart:async';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:smart_captcha/src/smart_captcha_attempt.dart';
import 'package:smart_captcha/src/smart_captcha_challenge_page.dart';
import 'package:smart_captcha/src/smart_captcha_page.dart';
import 'package:smart_captcha/src/smart_captcha_result.dart';
import 'package:smart_captcha/src/smart_captcha_web_view.dart';

/// Маршрут, в котором открывается задание. Закрытие маршрута любым способом
/// считается закрытием задания.
typedef SmartCaptchaRouteBuilder = Route<void> Function(Widget challenge);

typedef SmartCaptchaViewBuilder =
    SmartCaptchaView Function(Uri uri, SmartCaptchaAttempt attempt);

/// Проверка Yandex SmartCaptcha. Пока Яндекс не потребовал задание, человек
/// ничего не видит; задание открывается поверх текущего экрана.
class SmartCaptcha {
  const SmartCaptcha({
    required GlobalKey<NavigatorState> navigatorKey,
    SmartCaptchaRouteBuilder routeBuilder = SmartCaptchaChallengePage.route,
    @visibleForTesting
    SmartCaptchaViewBuilder viewBuilder = SmartCaptchaWebView.new,
  }) : _navigatorKey = navigatorKey,
       _routeBuilder = routeBuilder,
       _viewBuilder = viewBuilder;

  final GlobalKey<NavigatorState> _navigatorKey;
  final SmartCaptchaRouteBuilder _routeBuilder;
  final SmartCaptchaViewBuilder _viewBuilder;

  /// Проводит одну проверку. К моменту итога задание уже закрыто.
  ///
  /// [language] — код языка задания (`ru`, `en`, `kk`…).
  /// [isTest] — показывать задание всегда, только для отладки.
  /// [timeout] — сколько ждать токен или задание. Решать задание можно
  /// сколько угодно.
  /// [cancelled] — отмена снаружи, итог будет [SmartCaptchaDismissed].
  Future<SmartCaptchaResult> check({
    required String siteKey,
    required String language,
    bool isTest = false,
    Duration timeout = SmartCaptchaAttempt.defaultTimeout,
    Future<void>? cancelled,
  }) async {
    if (siteKey.isEmpty) return const SmartCaptchaNotLoaded();
    final attempt = SmartCaptchaAttempt(timeout: timeout);
    final view = _viewBuilder(
      SmartCaptchaPage.uri(
        siteKey: siteKey,
        language: language,
        isTest: isTest,
      ),
      attempt,
    );
    Route<void>? route;
    attempt.onChallengeShown = () {
      final navigator = _navigatorKey.currentState;
      if (navigator == null) return attempt.onCaptchaError();
      final challenge = _routeBuilder(view.build());
      route = challenge;
      unawaited(navigator.push(challenge).whenComplete(attempt.onDismissed));
    };
    unawaited(cancelled?.then((_) => attempt.onDismissed()));
    final started = view.run().catchError((Object error) {
      log('WebView не запустился', name: 'smart_captcha', error: error);
      attempt.onPageError();
    });
    final result = await attempt.result;
    _close(route);
    // Запуск не ждём: зависший WebView не должен задерживать приложение.
    unawaited(started.whenComplete(view.dispose));
    return result;
  }

  /// Снимает именно свой маршрут: поверх задания мог открыться другой экран.
  void _close(Route<void>? route) {
    if (route == null || !route.isActive) return;
    route.navigator?.removeRoute(route);
  }
}
