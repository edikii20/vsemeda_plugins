import 'package:flutter_test/flutter_test.dart';
import 'package:smart_captcha/src/smart_captcha_attempt.dart';
import 'package:smart_captcha/src/smart_captcha_result.dart';

void main() {
  const timeout = Duration(milliseconds: 20);
  late SmartCaptchaAttempt attempt;

  setUp(() => attempt = SmartCaptchaAttempt(timeout: timeout));

  Future<void> passTimeout() => Future<void>.delayed(timeout * 3);

  test('токен без задания', () async {
    attempt.onToken('token');
    final result = await attempt.result as SmartCaptchaPassed;
    expect(result.token, 'token');
    expect(result.isChallengeShown, isFalse);
  });

  test('токен после задания', () async {
    attempt
      ..onChallengeVisible()
      ..onToken('token');
    final result = await attempt.result as SmartCaptchaPassed;
    expect(result.isChallengeShown, isTrue);
  });

  test('пустой токен — проверка не загрузилась', () async {
    attempt.onToken('');
    expect(await attempt.result, isA<SmartCaptchaNotLoaded>());
  });

  test('о показе задания сообщается один раз', () {
    var shown = 0;
    attempt
      ..onChallengeShown = (() => shown++)
      ..onChallengeVisible()
      ..onChallengeVisible();
    expect(shown, 1);
  });

  test('тишина дольше срока — не загрузилась', () async {
    expect(await attempt.result, isA<SmartCaptchaNotLoaded>());
  });

  test('после показа задания срок не действует', () async {
    attempt.onChallengeVisible();
    await passTimeout();
    attempt.onToken('token');
    expect(await attempt.result, isA<SmartCaptchaPassed>());
  });

  test('ошибка страницы важна только до показа задания', () async {
    attempt
      ..onChallengeVisible()
      ..onPageError()
      ..onToken('token');
    expect(await attempt.result, isA<SmartCaptchaPassed>());

    final other = SmartCaptchaAttempt(timeout: timeout)..onPageError();
    expect(await other.result, isA<SmartCaptchaNotLoaded>());
  });

  test('ошибка капчи внутри задания завершает проверку', () async {
    attempt
      ..onChallengeVisible()
      ..onCaptchaError();
    expect(await attempt.result, isA<SmartCaptchaNotLoaded>());
  });

  test('первый итог окончательный', () async {
    var shown = 0;
    attempt
      ..onChallengeShown = (() => shown++)
      ..onDismissed()
      ..onToken('token')
      ..onCaptchaError()
      ..onChallengeVisible();
    expect(await attempt.result, isA<SmartCaptchaDismissed>());
    expect(shown, 0);
  });
}
