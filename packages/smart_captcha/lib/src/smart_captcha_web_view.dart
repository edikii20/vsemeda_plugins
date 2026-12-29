import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:smart_captcha/src/smart_captcha_attempt.dart';
import 'package:smart_captcha/src/smart_captcha_page.dart';

abstract interface class SmartCaptchaView {
  /// Запускает невидимую проверку.
  Future<void> run();

  /// Та же страница для показа на экране.
  Widget build();

  Future<void> dispose();
}

/// Страница капчи: сначала невидимая, при показе задания та же страница без
/// перезагрузки переходит в [build].
class SmartCaptchaWebView implements SmartCaptchaView {
  SmartCaptchaWebView(this._uri, this._attempt);

  static final _gestureRecognizers = {
    const Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
  };

  final Uri _uri;
  final SmartCaptchaAttempt _attempt;

  late final _headless = HeadlessInAppWebView(
    initialUrlRequest: URLRequest(url: WebUri.uri(_uri)),
    initialUserScripts: UnmodifiableListView([
      UserScript(
        source: SmartCaptchaPage.bridgeScript,
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
      ),
    ]),
    initialSettings: _settings,
    onWebViewCreated: _listen,
    onReceivedError: _onError,
    onReceivedHttpError: _onHttpError,
    onRenderProcessGone: (_, _) => _attempt.onCaptchaError(),
    onWebContentProcessDidTerminate: (_) => _attempt.onCaptchaError(),
    shouldOverrideUrlLoading: _onNavigation,
  );

  /// Без [InAppWebViewSettings.useOnRenderProcessGone] гибель процесса страницы
  /// закрывает на Android всё приложение.
  InAppWebViewSettings get _settings => InAppWebViewSettings(
    useShouldOverrideUrlLoading: true,
    useOnRenderProcessGone: true,
    javaScriptHandlersForMainFrameOnly: true,
  );

  @override
  Future<void> run() => _headless.run();

  /// Видимый виджет получает новый контроллер, обработчики прежнего к нему не
  /// переходят — подключаем их заново.
  @override
  Widget build() => InAppWebView(
    headlessWebView: _headless,
    gestureRecognizers: _gestureRecognizers,
    initialSettings: _settings,
    onWebViewCreated: _listen,
    onReceivedError: _onError,
    onReceivedHttpError: _onHttpError,
    onRenderProcessGone: (_, _) => _attempt.onCaptchaError(),
    onWebContentProcessDidTerminate: (_) => _attempt.onCaptchaError(),
    shouldOverrideUrlLoading: _onNavigation,
  );

  @override
  Future<void> dispose() => _headless.dispose();

  void _listen(InAppWebViewController controller) =>
      controller.addJavaScriptHandler(
        handlerName: SmartCaptchaPage.handlerName,
        callback: _onEvent,
      );

  void _onEvent(List<dynamic> arguments) {
    switch (arguments) {
      case ['token', final String token]:
        _attempt.onToken(token);
      case ['visible', ...]:
        _attempt.onChallengeVisible();
      case ['hidden', ...]:
        _attempt.onDismissed();
      case ['error', ...]:
        _attempt.onCaptchaError();
    }
  }

  void _onError(
    InAppWebViewController _,
    WebResourceRequest request,
    WebResourceError _,
  ) {
    if (request.isForMainFrame ?? true) _attempt.onPageError();
  }

  void _onHttpError(
    InAppWebViewController _,
    WebResourceRequest request,
    WebResourceResponse _,
  ) {
    if (request.isForMainFrame ?? true) _attempt.onPageError();
  }

  Future<NavigationActionPolicy> _onNavigation(
    InAppWebViewController _,
    NavigationAction action,
  ) async {
    final uri = action.request.url?.uriValue;
    if (!action.isForMainFrame || uri == null || SmartCaptchaPage.isOwn(uri)) {
      return NavigationActionPolicy.ALLOW;
    }
    if (uri.isScheme('https')) {
      unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
    }
    return NavigationActionPolicy.CANCEL;
  }
}
