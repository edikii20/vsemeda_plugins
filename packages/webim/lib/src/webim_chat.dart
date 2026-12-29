import 'package:flutter/services.dart';
import 'package:webim/src/webim_chat_event.dart';
import 'package:webim/src/webim_message.dart';

/// Чат поддержки Webim. В приложении открыт не больше чем один.
///
/// Ошибки приходят исключением [PlatformException]. Пока чат не открыт или уже
/// закрыт, его код — [noSession].
abstract final class WebimChat {
  static const _methods = MethodChannel('io.github.edikii20.webim/methods');
  static const _events = EventChannel('io.github.edikii20.webim/events');

  /// Код ошибки: чат не открыт.
  static const noSession = 'no_session';

  /// Изменения ленты. Подписываться можно до [open], иначе первые события
  /// пройдут мимо.
  static final Stream<WebimChatEvent> events = _events
      .receiveBroadcastStream()
      .map((event) => WebimChatEvent.fromMap(event as Map<Object?, Object?>));

  /// Открывает чат. Предыдущий, если он был, закрывается.
  ///
  /// Оператор увидит чат после первого сообщения посетителя: само открытие
  /// экрана диалог не начинает.
  ///
  /// [visitorFields] — подписанный JSON для входа. Без него посетитель
  /// анонимный. [pushToken] включает пуши о новых сообщениях.
  static Future<void> open({
    required String accountName,
    required String location,
    String? visitorFields,
    String? pushToken,
  }) => _methods.invokeMethod<void>('open', {
    'accountName': accountName,
    'location': location,
    'visitorFields': visitorFields,
    'pushToken': pushToken,
  });

  /// Закрывает чат. Повторный вызов ничего не делает.
  static Future<void> close() => _methods.invokeMethod<void>('close');

  /// Последние сообщения, от старых к новым.
  static Future<List<WebimMessage>> lastMessages({required int limit}) =>
      _messages('lastMessages', limit);

  /// Сообщения перед уже загруженными. Пустой список — история закончилась.
  static Future<List<WebimMessage>> previousMessages({required int limit}) =>
      _messages('previousMessages', limit);

  static Future<void> sendText(String text) =>
      _methods.invokeMethod<void>('sendText', {'text': text});

  /// Отправляет файл.
  ///
  /// На Android завершается вместе с загрузкой: при ошибке SDK убирает
  /// сообщение из ленты, и узнать о ней можно только из исключения. На iOS
  /// завершается сразу, а ошибка приходит в ленту вложением с состоянием
  /// [WebimAttachmentState.failed].
  static Future<void> sendFile({
    required Uint8List bytes,
    required String name,
    required String mimeType,
  }) => _methods.invokeMethod<void>('sendFile', {
    'bytes': bytes,
    'name': name,
    'mimeType': mimeType,
  });

  /// Нажимает кнопку бота.
  static Future<void> pressButton({
    required WebimKeyboard keyboard,
    required WebimButton button,
  }) => _methods.invokeMethod<void>('pressButton', {
    'requestId': keyboard.requestId,
    'buttonId': button.id,
  });

  static Future<List<WebimMessage>> _messages(String method, int limit) async {
    final messages = await _methods.invokeListMethod<Object?>(method, {
      'limit': limit,
    });
    return [
      for (final message in messages ?? const <Object?>[])
        WebimMessage.fromMap(message! as Map<Object?, Object?>),
    ];
  }
}
