import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_captcha/smart_captcha.dart';
import 'package:smart_captcha/src/smart_captcha_attempt.dart';
import 'package:smart_captcha/src/smart_captcha_web_view.dart';

class _FakeView implements SmartCaptchaView {
  _FakeView(this.uri, this.attempt, {this.runError});

  final Uri uri;
  final SmartCaptchaAttempt attempt;
  final Object? runError;
  bool isDisposed = false;

  @override
  Future<void> run() async {
    if (runError case final error?) throw error;
  }

  @override
  Widget build() => const Text('задание');

  @override
  Future<void> dispose() async => isDisposed = true;
}

void main() {
  late GlobalKey<NavigatorState> navigatorKey;
  late _FakeView view;
  Object? runError;

  setUp(() {
    navigatorKey = GlobalKey<NavigatorState>();
    runError = null;
  });

  SmartCaptcha captcha() => SmartCaptcha(
    navigatorKey: navigatorKey,
    viewBuilder: (uri, attempt) =>
        view = _FakeView(uri, attempt, runError: runError),
  );

  Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(navigatorKey: navigatorKey, home: const Text('вход')),
  );

  Future<SmartCaptchaResult> start({Future<void>? cancelled}) =>
      captcha().check(siteKey: 'site', language: 'ru', cancelled: cancelled);

  testWidgets('без задания на экране ничего не меняется', (tester) async {
    await pumpApp(tester);
    final result = start();
    view.attempt.onToken('token');
    await tester.pumpAndSettle();
    expect((await result as SmartCaptchaPassed).token, 'token');
    expect(find.text('вход'), findsOneWidget);
    expect(view.uri.queryParameters['hl'], 'ru');
    expect(view.isDisposed, isTrue);
  });

  testWidgets('решённое задание закрывается само', (tester) async {
    await pumpApp(tester);
    final result = start();
    view.attempt.onChallengeVisible();
    await tester.pumpAndSettle();
    expect(find.text('задание'), findsOneWidget);
    view.attempt.onToken('token');
    expect((await result as SmartCaptchaPassed).isChallengeShown, isTrue);
    await tester.pumpAndSettle();
    expect(find.text('задание'), findsNothing);
    expect(find.text('вход'), findsOneWidget);
  });

  testWidgets('крестик закрывает задание', (tester) async {
    await pumpApp(tester);
    final result = start();
    view.attempt.onChallengeVisible();
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(await result, isA<SmartCaptchaDismissed>());
    expect(find.text('вход'), findsOneWidget);
  });

  testWidgets('системное «Назад» закрывает задание', (tester) async {
    await pumpApp(tester);
    final result = start();
    view.attempt.onChallengeVisible();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(await result, isA<SmartCaptchaDismissed>());
    expect(find.text('вход'), findsOneWidget);
  });

  testWidgets('отмена снимает задание, а не экран поверх него', (tester) async {
    await pumpApp(tester);
    final cancel = Completer<void>();
    final result = start(cancelled: cancel.future);
    view.attempt.onChallengeVisible();
    await tester.pumpAndSettle();
    unawaited(
      navigatorKey.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Text('поверх')),
      ),
    );
    await tester.pumpAndSettle();
    cancel.complete();
    await tester.pumpAndSettle();
    expect(await result, isA<SmartCaptchaDismissed>());
    expect(find.text('поверх'), findsOneWidget);
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('вход'), findsOneWidget);
    expect(find.text('задание'), findsNothing);
  });

  testWidgets('отмена до задания ничего не открывает', (tester) async {
    await pumpApp(tester);
    final result = start(cancelled: Future<void>.value());
    expect(await result, isA<SmartCaptchaDismissed>());
    view.attempt.onChallengeVisible();
    await tester.pumpAndSettle();
    expect(find.text('задание'), findsNothing);
  });

  testWidgets('WebView не запустился', (tester) async {
    await pumpApp(tester);
    runError = StateError('нет WebView');
    expect(await start(), isA<SmartCaptchaNotLoaded>());
    await tester.pumpAndSettle();
    expect(view.isDisposed, isTrue);
  });

  testWidgets('задание негде показать', (tester) async {
    final result = start();
    view.attempt.onChallengeVisible();
    expect(await result, isA<SmartCaptchaNotLoaded>());
  });

  test('пустой ключ — проверка не загрузилась', () async {
    final result = await captcha().check(siteKey: '', language: 'ru');
    expect(result, isA<SmartCaptchaNotLoaded>());
  });
}
