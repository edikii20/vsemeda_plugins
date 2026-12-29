import 'package:debug_panel/src/infrastructure/debug_buffers.dart';
import 'package:flutter/material.dart';

/// Единая точка правды для раскраски сетевых запросов: палитру, цвета
/// статусов и методов используют секция «Сеть», инспектор и деталка запроса.

// ── Палитра страниц сети ─────────────────────────────────────────────────
const kNetBg = Color(0xff0F0F12);
const kNetCard = Color(0xff17171C);
const kNetBorder = Color(0xff2A2A30);

/// Акцент интерактивного текста (ссылки «сбросить фильтры» и т.п.) — тот же,
/// что в секции логов.
const kNetLink = Color(0xffA48BFF);

/// Порог и цвет подсветки медленного запроса.
const kNetSlowMs = 1500;
const kNetSlowColor = Color(0xffFFB74D);

/// Группа статусов — единица фильтрации и раскраски. `failed` — сетевая
/// ошибка (таймаут, нет соединения), в отличие от HTTP-кодов 4xx/5xx.
enum NetStatusGroup {
  pending,
  success,
  redirect,
  clientError,
  serverError,
  failed,
}

class NetStatusStyle {
  final Color color;
  final String label;
  final IconData icon;
  const NetStatusStyle(this.color, this.label, this.icon);
}

NetStatusStyle netStatusStyle(NetStatusGroup g) {
  switch (g) {
    case NetStatusGroup.pending:
      return const NetStatusStyle(
        Color(0xff8A8A93),
        'в полёте',
        Icons.hourglass_empty,
      );
    case NetStatusGroup.success:
      return const NetStatusStyle(
        Color(0xff34D399),
        '2xx',
        Icons.check_circle_outline,
      );
    case NetStatusGroup.redirect:
      return const NetStatusStyle(Color(0xff4FC3F7), '3xx', Icons.alt_route);
    case NetStatusGroup.clientError:
      return const NetStatusStyle(
        Color(0xffFFB74D),
        '4xx',
        Icons.report_gmailerrorred,
      );
    case NetStatusGroup.serverError:
      return const NetStatusStyle(Color(0xffFF5252), '5xx', Icons.dns_outlined);
    case NetStatusGroup.failed:
      return const NetStatusStyle(
        Color(0xffFF2D55),
        'ошибка',
        Icons.wifi_off_outlined,
      );
  }
}

/// Коды < 300 (включая редкие 1xx) считаем успехом — отдельная группа под
/// 1xx только замусорила бы фильтры.
NetStatusGroup networkStatusGroup(NetworkEntry e) {
  if (e.errorMessage != null) return NetStatusGroup.failed;
  final s = e.statusCode;
  if (s == null) return NetStatusGroup.pending;
  if (s >= 500) return NetStatusGroup.serverError;
  if (s >= 400) return NetStatusGroup.clientError;
  if (s >= 300) return NetStatusGroup.redirect;
  return NetStatusGroup.success;
}

Color networkStatusColor(NetworkEntry e) =>
    netStatusStyle(networkStatusGroup(e)).color;

/// Текст пилюли: HTTP-код, `ERR` для сетевой ошибки, `…` для незавершённого.
String networkStatusLabel(NetworkEntry e) =>
    e.statusCode?.toString() ?? (e.errorMessage != null ? 'ERR' : '…');

/// Порядок, в котором методы показываются в фильтре. Неизвестные уходят в
/// конец по алфавиту.
const kNetworkMethodOrder = [
  'GET',
  'POST',
  'PUT',
  'PATCH',
  'DELETE',
  'HEAD',
  'OPTIONS',
];

/// Цвета по привычной конвенции API-клиентов: чтение — зелёное, изменение —
/// оранжевое, удаление — красное, служебные — синие.
Color networkMethodColor(String method) {
  switch (method.toUpperCase()) {
    case 'GET':
      return const Color(0xff34D399);
    case 'POST':
    case 'PUT':
    case 'PATCH':
      return const Color(0xffFFB74D);
    case 'DELETE':
      return const Color(0xffFF5252);
    case 'HEAD':
    case 'OPTIONS':
      return const Color(0xff4FC3F7);
    default:
      return const Color(0xffA48BFF);
  }
}
