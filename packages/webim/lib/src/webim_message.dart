import 'package:flutter/foundation.dart';

/// Вид сообщения. [sdkName] — имя из Webim SDK, одинаковое на Android и iOS.
enum WebimMessageType {
  visitor('VISITOR'),
  fileFromVisitor('FILE_FROM_VISITOR'),
  stickerFromVisitor('STICKER_VISITOR'),

  /// Посетитель нажал кнопку бота, выбор лежит в [WebimMessage.pressedButton].
  buttonPress('KEYBOARD_RESPONSE'),
  operator('OPERATOR'),
  fileFromOperator('FILE_FROM_OPERATOR'),

  /// Бот предлагает кнопки, они лежат в [WebimMessage.keyboard].
  keyboard('KEYBOARD'),

  /// Оператор просит оставить контакты.
  contactRequest('CONTACT_REQUEST'),
  actionRequest('ACTION_REQUEST'),
  info('INFO'),
  operatorBusy('OPERATOR_BUSY'),

  /// SDK прислал вид, о котором пакет не знает.
  unknown('UNKNOWN');

  const WebimMessageType(this.sdkName);

  final String sdkName;

  /// Сообщение отправил сам посетитель.
  bool get isFromVisitor => switch (this) {
    visitor || fileFromVisitor || stickerFromVisitor || buttonPress => true,
    _ => false,
  };
}

/// Сообщение ленты.
@immutable
class WebimMessage {
  const WebimMessage({
    required this.id,
    required this.type,
    required this.time,
    this.serverId,
    this.text = '',
    this.isSent = true,
    this.isRead = false,
    this.senderName = '',
    this.senderAvatarUrl,
    this.attachment,
    this.keyboard,
    this.pressedButton,
  });

  factory WebimMessage.fromMap(Map<Object?, Object?> map) {
    final attachment = map['attachment'] as Map<Object?, Object?>?;
    final keyboard = map['keyboard'] as Map<Object?, Object?>?;
    final pressedButton = map['pressedButton'] as Map<Object?, Object?>?;
    return WebimMessage(
      id: map['id']! as String,
      serverId: _filled(map['serverId']),
      type: WebimMessageType.values.firstWhere(
        (type) => type.sdkName == map['type'],
        orElse: () => WebimMessageType.unknown,
      ),
      time: DateTime.fromMillisecondsSinceEpoch(map['time']! as int),
      text: map['text'] as String? ?? '',
      isSent: map['isSent'] as bool? ?? true,
      isRead: map['isRead'] as bool? ?? false,
      senderName: map['senderName'] as String? ?? '',
      senderAvatarUrl: _filled(map['senderAvatarUrl']),
      attachment: attachment == null
          ? null
          : WebimAttachment.fromMap(attachment),
      keyboard: keyboard == null ? null : WebimKeyboard.fromMap(keyboard),
      pressedButton: pressedButton == null
          ? null
          : WebimButton.fromMap(pressedButton),
    );
  }

  /// Идентификатор, который не меняется после отправки на сервер.
  final String id;

  /// Идентификатор на сервере. Пока сообщение отправляется, его нет.
  final String? serverId;
  final WebimMessageType type;
  final DateTime time;
  final String text;

  /// false, пока сообщение отправляется.
  final bool isSent;

  /// Оператор прочитал сообщение посетителя.
  final bool isRead;
  final String senderName;
  final String? senderAvatarUrl;

  /// Есть у файловых сообщений, но может отсутствовать, пока файл отправляется.
  final WebimAttachment? attachment;
  final WebimKeyboard? keyboard;
  final WebimButton? pressedButton;

  /// Это то же сообщение, возможно в другом состоянии.
  ///
  /// Один и тот же текст до и после ответа сервера совпадает по [id], а
  /// загруженный из истории — по [serverId].
  bool isSameAs(WebimMessage other) =>
      id == other.id || (serverId != null && serverId == other.serverId);
}

/// Состояние вложения.
enum WebimAttachmentState {
  uploading('UPLOAD'),

  /// Файл загружен и проверяется на сервере.
  checking('EXTERNAL_CHECKS'),
  ready('READY'),
  failed('ERROR');

  const WebimAttachmentState(this.sdkName);

  final String sdkName;
}

@immutable
class WebimAttachment {
  const WebimAttachment({
    required this.state,
    this.files = const [],
    this.errorMessage,
  });

  factory WebimAttachment.fromMap(Map<Object?, Object?> map) => WebimAttachment(
    state: WebimAttachmentState.values.firstWhere(
      (state) => state.sdkName == map['state'],
      orElse: () => WebimAttachmentState.ready,
    ),
    files: [
      for (final file in map['files'] as List<Object?>? ?? const [])
        WebimFile.fromMap(file! as Map<Object?, Object?>),
    ],
    errorMessage: _filled(map['errorMessage']),
  );

  final WebimAttachmentState state;
  final List<WebimFile> files;

  /// Причина ошибки от сервера, если он её назвал.
  final String? errorMessage;

  /// Первый файл. Обычно он единственный.
  WebimFile? get file => files.isEmpty ? null : files.first;
}

@immutable
class WebimFile {
  const WebimFile({this.name = '', this.mimeType = '', this.url, this.size});

  factory WebimFile.fromMap(Map<Object?, Object?> map) => WebimFile(
    name: map['name'] as String? ?? '',
    mimeType: map['mimeType'] as String? ?? '',
    url: _filled(map['url']),
    size: map['size'] as int?,
  );

  final String name;
  final String mimeType;

  /// Короткоживущая ссылка, привязанная к сессии. Хранить её нельзя.
  final String? url;

  /// Размер в байтах.
  final int? size;

  bool get isImage => mimeType.contains('image');
  bool get isVideo => mimeType.contains('video');
}

/// Состояние кнопок бота.
enum WebimKeyboardState {
  /// Ждут нажатия.
  pending('PENDING'),
  completed('COMPLETED'),
  cancelled('CANCELLED');

  const WebimKeyboardState(this.sdkName);

  final String sdkName;
}

@immutable
class WebimKeyboard {
  const WebimKeyboard({
    required this.state,
    required this.requestId,
    this.buttons = const [],
  });

  factory WebimKeyboard.fromMap(Map<Object?, Object?> map) => WebimKeyboard(
    state: WebimKeyboardState.values.firstWhere(
      (state) => state.sdkName == map['state'],
      orElse: () => WebimKeyboardState.cancelled,
    ),
    requestId: map['requestId'] as String? ?? '',
    buttons: [
      for (final button in map['buttons'] as List<Object?>? ?? const [])
        WebimButton.fromMap(button! as Map<Object?, Object?>),
    ],
  );

  final WebimKeyboardState state;

  /// Идентификатор, по которому сервер узнаёт, на какой запрос нажали.
  final String requestId;
  final List<WebimButton> buttons;
}

@immutable
class WebimButton {
  const WebimButton({required this.id, required this.text});

  factory WebimButton.fromMap(Map<Object?, Object?> map) => WebimButton(
    id: map['id'] as String? ?? '',
    text: map['text'] as String? ?? '',
  );

  final String id;
  final String text;
}

String? _filled(Object? value) =>
    value is String && value.isNotEmpty ? value : null;
