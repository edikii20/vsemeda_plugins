import 'package:flutter/foundation.dart';
import 'package:webim/src/webim_message.dart';

/// Изменение ленты.
@immutable
sealed class WebimChatEvent {
  const WebimChatEvent();

  factory WebimChatEvent.fromMap(Map<Object?, Object?> map) {
    WebimMessage message(String key) =>
        WebimMessage.fromMap(map[key]! as Map<Object?, Object?>);
    return switch (map['event']) {
      'added' => WebimMessageAdded(message('message')),
      'changed' => WebimMessageChanged(
        from: message('from'),
        to: message('message'),
      ),
      'removed' => WebimMessageRemoved(message('message')),
      'cleared' => const WebimChatCleared(),
      final event => throw FormatException('Неизвестное событие Webim: $event'),
    };
  }
}

final class WebimMessageAdded extends WebimChatEvent {
  const WebimMessageAdded(this.message);

  final WebimMessage message;
}

final class WebimMessageChanged extends WebimChatEvent {
  const WebimMessageChanged({required this.from, required this.to});

  final WebimMessage from;
  final WebimMessage to;
}

final class WebimMessageRemoved extends WebimChatEvent {
  const WebimMessageRemoved(this.message);

  final WebimMessage message;
}

/// Удалены все сообщения.
final class WebimChatCleared extends WebimChatEvent {
  const WebimChatCleared();
}
