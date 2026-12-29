import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webim/webim.dart';

const _methods = MethodChannel('io.github.edikii20.webim/methods');
const _events = EventChannel('io.github.edikii20.webim/events');

const _message = {'id': '1', 'type': 'VISITOR', 'time': 0, 'text': 'Привет'};

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  final calls = <MethodCall>[];
  Object? answer;

  setUp(() {
    calls.clear();
    answer = null;
    messenger.setMockMethodCallHandler(_methods, (call) async {
      calls.add(call);
      return answer;
    });
  });

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(_methods, null)
      ..setMockStreamHandler(_events, null);
  });

  test('open передаёт вход и токен без изменений', () async {
    await WebimChat.open(
      accountName: 'demo',
      location: 'mobile',
      visitorFields: '{"hash":"h"}',
      pushToken: 'token',
    );

    expect(calls.single.method, 'open');
    expect(calls.single.arguments, {
      'accountName': 'demo',
      'location': 'mobile',
      'visitorFields': '{"hash":"h"}',
      'pushToken': 'token',
    });
  });

  test('close, sendText и sendFile вызывают плагин', () async {
    final bytes = Uint8List.fromList([1, 2]);
    await WebimChat.sendText('Привет');
    await WebimChat.sendFile(
      bytes: bytes,
      name: 'a.jpeg',
      mimeType: 'image/jpeg',
    );
    await WebimChat.close();

    expect(calls.map((call) => call.method), ['sendText', 'sendFile', 'close']);
    expect(calls[0].arguments, {'text': 'Привет'});
    expect(calls[1].arguments, {
      'bytes': bytes,
      'name': 'a.jpeg',
      'mimeType': 'image/jpeg',
    });
  });

  test('pressButton отвечает на свой запрос бота', () async {
    await WebimChat.pressButton(
      keyboard: const WebimKeyboard(
        state: WebimKeyboardState.pending,
        requestId: 'request-1',
      ),
      button: const WebimButton(id: '2', text: 'Нет'),
    );

    expect(calls.single.arguments, {'requestId': 'request-1', 'buttonId': '2'});
  });

  test('история приходит списком сообщений', () async {
    answer = [_message];

    final last = await WebimChat.lastMessages(limit: 20);
    final previous = await WebimChat.previousMessages(limit: 10);

    expect(last.single.text, 'Привет');
    expect(previous.single.id, '1');
    expect(calls.map((call) => call.arguments), [
      {'limit': 20},
      {'limit': 10},
    ]);
  });

  test('ошибка плагина доходит до приложения', () async {
    messenger.setMockMethodCallHandler(
      _methods,
      (call) async => throw PlatformException(code: WebimChat.noSession),
    );

    await expectLater(
      WebimChat.sendText('Привет'),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'code',
          WebimChat.noSession,
        ),
      ),
    );
  });

  test('события ленты разбираются, повторная подписка работает', () async {
    MockStreamHandlerEventSink? sink;
    messenger.setMockStreamHandler(
      _events,
      MockStreamHandler.inline(onListen: (_, events) => sink = events),
    );

    for (var visit = 0; visit < 2; visit++) {
      final received = <WebimChatEvent>[];
      final errors = <Object>[];
      final subscription = WebimChat.events.listen(
        received.add,
        onError: errors.add,
      );
      await pumpEventQueue();
      sink!
        ..success({'event': 'added', 'message': _message})
        ..success({'event': 'nonsense'})
        ..success({
          'event': 'changed',
          'from': _message,
          'message': {..._message, 'text': 'Пока'},
        })
        ..success({'event': 'removed', 'message': _message})
        ..success({'event': 'cleared'});
      await pumpEventQueue();

      expect(errors.single, isFormatException);
      expect(received, hasLength(4));
      expect((received[0] as WebimMessageAdded).message.text, 'Привет');
      expect((received[1] as WebimMessageChanged).to.text, 'Пока');
      expect(received[2], isA<WebimMessageRemoved>());
      expect(received[3], isA<WebimChatCleared>());
      await subscription.cancel();
    }
  });

  test('экран, открытый до закрытия прошлого, получает события', () async {
    MockStreamHandlerEventSink? sink;
    messenger.setMockStreamHandler(
      _events,
      MockStreamHandler.inline(
        onListen: (_, events) => sink = events,
        onCancel: (_) => sink = null,
      ),
    );
    final received = <WebimChatEvent>[];
    final previous = WebimChat.events.listen((_) {});
    await pumpEventQueue();
    final next = WebimChat.events.listen(received.add);
    unawaited(previous.cancel());
    await pumpEventQueue();

    sink!.success({'event': 'cleared'});
    await pumpEventQueue();

    expect(received.single, isA<WebimChatCleared>());
    await next.cancel();
  });
}
