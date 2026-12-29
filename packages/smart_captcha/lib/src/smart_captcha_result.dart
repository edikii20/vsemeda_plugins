/// Итог одной проверки Yandex SmartCaptcha.
sealed class SmartCaptchaResult {
  const SmartCaptchaResult();
}

final class SmartCaptchaPassed extends SmartCaptchaResult {
  final String token;
  final bool isChallengeShown;

  const SmartCaptchaPassed(this.token, {required this.isChallengeShown});
}

/// Задание закрыл пользователь либо проверку отменило приложение.
final class SmartCaptchaDismissed extends SmartCaptchaResult {
  const SmartCaptchaDismissed();
}

final class SmartCaptchaNotLoaded extends SmartCaptchaResult {
  const SmartCaptchaNotLoaded();
}
