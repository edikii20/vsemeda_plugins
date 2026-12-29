import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:smart_captcha/src/smart_captcha_result.dart';

/// Состояние одной проверки: сводит события страницы к единственному итогу.
/// Первый итог окончательный, всё пришедшее позже отбрасывается.
class SmartCaptchaAttempt {
  /// Страница может замолчать без ошибки, поэтому тишину ограничиваем сроком.
  /// После показа задания он не действует.
  static const defaultTimeout = Duration(seconds: 15);

  SmartCaptchaAttempt({Duration timeout = defaultTimeout}) {
    _timer = Timer(timeout, onCaptchaError);
  }

  final _result = Completer<SmartCaptchaResult>();
  late final Timer _timer;
  bool _isChallengeShown = false;

  VoidCallback? onChallengeShown;

  Future<SmartCaptchaResult> get result => _result.future;

  void onToken(String token) => _finish(
    token.isEmpty
        ? const SmartCaptchaNotLoaded()
        : SmartCaptchaPassed(token, isChallengeShown: _isChallengeShown),
  );

  void onChallengeVisible() {
    if (_result.isCompleted || _isChallengeShown) return;
    _isChallengeShown = true;
    _timer.cancel();
    onChallengeShown?.call();
  }

  void onDismissed() => _finish(const SmartCaptchaDismissed());

  /// Ошибка загрузки страницы. При открытом задании страница уже загружена:
  /// такую ошибку даёт, например, отменённый переход по внешней ссылке.
  void onPageError() {
    if (!_isChallengeShown) onCaptchaError();
  }

  void onCaptchaError() => _finish(const SmartCaptchaNotLoaded());

  void _finish(SmartCaptchaResult result) {
    if (_result.isCompleted) return;
    _timer.cancel();
    _result.complete(result);
  }
}
