import 'dart:convert';

/// Собирает подписанные поля посетителя в JSON, который ждёт Webim.
///
/// Нужен, когда сервер отдаёт только подпись [hash], а поля приложение знает
/// само. Подпись считается от всех полей, поэтому состав [fields] должен
/// совпадать с тем, что подписал сервер.
///
/// Возвращает null, если подпись или одно из полей пустые: такой набор Webim
/// отклонит, и чат лучше открыть без входа.
String? webimVisitorFields({
  required String? hash,
  required Map<String, String?> fields,
}) {
  if (hash == null || hash.isEmpty || fields.isEmpty) return null;
  if (fields.values.any((value) => value == null || value.isEmpty)) return null;
  return jsonEncode({'hash': hash, 'fields': fields});
}
