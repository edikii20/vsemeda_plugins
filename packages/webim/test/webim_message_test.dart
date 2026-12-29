import 'package:flutter_test/flutter_test.dart';
import 'package:webim/webim.dart';

Map<Object?, Object?> _map([Map<Object?, Object?> extra = const {}]) => {
  'id': 'client-1',
  'type': 'VISITOR',
  'time': 1700000000000,
  ...extra,
};

void main() {
  test('читает сообщение посетителя', () {
    final message = WebimMessage.fromMap(
      _map({
        'serverId': 'server-1',
        'text': 'Здравствуйте',
        'isSent': false,
        'isRead': true,
        'senderName': 'Гость',
        'senderAvatarUrl': 'https://example.com/a.png',
      }),
    );

    expect(message.id, 'client-1');
    expect(message.serverId, 'server-1');
    expect(message.type, WebimMessageType.visitor);
    expect(message.time.millisecondsSinceEpoch, 1700000000000);
    expect(message.text, 'Здравствуйте');
    expect(message.isSent, isFalse);
    expect(message.isRead, isTrue);
    expect(message.senderName, 'Гость');
    expect(message.senderAvatarUrl, 'https://example.com/a.png');
  });

  test('пустые строки и отсутствующие ключи не ломают разбор', () {
    final message = WebimMessage.fromMap(
      _map({'serverId': '', 'senderAvatarUrl': '', 'attachment': null}),
    );

    expect(message.serverId, isNull);
    expect(message.senderAvatarUrl, isNull);
    expect(message.attachment, isNull);
    expect(message.keyboard, isNull);
    expect(message.text, isEmpty);
  });

  test('каждый вид из SDK распознаётся, новый становится unknown', () {
    for (final type in WebimMessageType.values) {
      expect(WebimMessage.fromMap(_map({'type': type.sdkName})).type, type);
    }
    expect(
      WebimMessage.fromMap(_map({'type': 'SOMETHING_NEW'})).type,
      WebimMessageType.unknown,
    );
  });

  test('посетителю принадлежат его текст, файлы, стикеры и кнопки', () {
    expect(WebimMessageType.values.where((type) => type.isFromVisitor), [
      WebimMessageType.visitor,
      WebimMessageType.fileFromVisitor,
      WebimMessageType.stickerFromVisitor,
      WebimMessageType.buttonPress,
    ]);
  });

  test('читает вложение с несколькими файлами', () {
    final attachment = WebimMessage.fromMap(
      _map({
        'type': 'FILE_FROM_OPERATOR',
        'attachment': {
          'state': 'READY',
          'files': [
            {
              'name': 'a.jpg',
              'mimeType': 'image/jpeg',
              'url': 'https://example.com/a.jpg',
              'size': 42,
            },
            {'name': 'b.mp4', 'mimeType': 'video/mp4', 'url': ''},
          ],
        },
      }),
    ).attachment!;

    expect(attachment.state, WebimAttachmentState.ready);
    expect(attachment.files, hasLength(2));
    expect(attachment.file!.name, 'a.jpg');
    expect(attachment.file!.isImage, isTrue);
    expect(attachment.file!.size, 42);
    expect(attachment.files.last.isVideo, isTrue);
    expect(attachment.files.last.url, isNull);
  });

  test('читает ошибку загрузки', () {
    final attachment = WebimAttachment.fromMap(const {
      'state': 'ERROR',
      'files': <Object?>[],
      'errorMessage': 'Слишком большой файл',
    });

    expect(attachment.state, WebimAttachmentState.failed);
    expect(attachment.errorMessage, 'Слишком большой файл');
    expect(attachment.file, isNull);
  });

  test('читает кнопки бота и выбранную кнопку', () {
    final message = WebimMessage.fromMap(
      _map({
        'type': 'KEYBOARD',
        'keyboard': {
          'state': 'PENDING',
          'requestId': 'request-1',
          'buttons': [
            {'id': '1', 'text': 'Да'},
            {'id': '2', 'text': 'Нет'},
          ],
        },
        'pressedButton': {'id': '2', 'text': 'Нет'},
      }),
    );

    expect(message.keyboard!.state, WebimKeyboardState.pending);
    expect(message.keyboard!.requestId, 'request-1');
    expect(message.keyboard!.buttons.map((button) => button.text), [
      'Да',
      'Нет',
    ]);
    expect(message.pressedButton!.id, '2');
  });

  group('isSameAs', () {
    WebimMessage message(String id, {String? serverId}) => WebimMessage(
      id: id,
      serverId: serverId,
      type: WebimMessageType.visitor,
      time: DateTime(2026),
    );

    test('узнаёт сообщение после ответа сервера', () {
      expect(message('1').isSameAs(message('1', serverId: 's1')), isTrue);
    });

    test('узнаёт сообщение из истории по идентификатору сервера', () {
      expect(
        message('1', serverId: 's1').isSameAs(message('2', serverId: 's1')),
        isTrue,
      );
    });

    test('не путает два неотправленных сообщения', () {
      expect(message('1').isSameAs(message('2')), isFalse);
    });
  });
}
