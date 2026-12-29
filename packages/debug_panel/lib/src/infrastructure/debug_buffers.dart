import 'dart:async';

import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/infrastructure/debug_ring_buffer.dart';

class NetworkEntry {
  final DateTime startedAt;
  final String method;
  final String url;
  final Map<String, dynamic> requestHeaders;
  final dynamic requestBody;
  final Map<String, dynamic>? queryParams;
  final String? label;
  int? statusCode;
  String? statusMessage;
  Map<String, dynamic>? responseHeaders;
  dynamic responseBody;
  String? errorMessage;
  String? errorType;
  String? fault;
  Duration? duration;
  bool get isError =>
      errorMessage != null || (statusCode != null && statusCode! >= 400);
  bool get isPending => statusCode == null && errorMessage == null;

  NetworkEntry({
    required this.startedAt,
    required this.method,
    required this.url,
    required this.requestHeaders,
    required this.requestBody,
    required this.queryParams,
    this.label,
  });
}

/// Уровни логов по возрастанию критичности. `fatal` — краши (uncaught /
/// render error), выделяются отдельно от обычных `error`.
enum LogLevel { debug, info, warning, error, fatal }

class LogEntry {
  final DateTime time;
  final LogLevel level;
  final String message;
  final String? stackTrace;

  /// Источник записи: `FlutterError`, `Zone`, `ErrorWidget`, `print` и т.п.
  /// Помогает QA понять, откуда лог, без чтения стека.
  final String? source;

  const LogEntry({
    required this.time,
    required this.level,
    required this.message,
    this.stackTrace,
    this.source,
  });

  bool get hasStack => stackTrace != null && stackTrace!.trim().isNotEmpty;
}

class AnalyticsEntry {
  final DateTime time;

  /// Фактическое имя события, которое ушло в аналитику (из маппера стратегии,
  /// напр. `profile_filled`). Если событие не мапится в имя — падает обратно
  /// на имя класса.
  final String eventName;

  /// Имя класса события (`Analytics...Event`) — для детальной карточки.
  final String eventClass;
  final String? screen;
  final Map<String, dynamic> data;
  final bool isECommerce;

  /// В какие аналитики (стратегии) реально ушло событие — имена стратегий,
  /// напр. `['appmetrica', 'appsflyer']`.
  final List<String> destinations;

  const AnalyticsEntry({
    required this.time,
    required this.eventName,
    required this.eventClass,
    required this.data,
    this.screen,
    this.isECommerce = false,
    this.destinations = const [],
  });
}

class GetxLogEntry {
  final DateTime time;
  final String text;
  final bool isError;

  const GetxLogEntry({
    required this.time,
    required this.text,
    this.isError = false,
  });
}

/// Центральные ring-буферы для debug-меню. Доступны всегда, но push'ятся
/// только когда [DebugPanelGate.isEnabled] == true (источники обязаны
/// проверять gate перед вызовом add).
class DebugBuffers {
  DebugBuffers._();

  static final network = DebugRingBuffer<NetworkEntry>(maxSize: 100);
  static final logs = DebugRingBuffer<LogEntry>(maxSize: 500);
  static final analytics = DebugRingBuffer<AnalyticsEntry>(maxSize: 300);

  /// Broadcast «только что залогированного» события — источник для
  /// realtime-тостов поверх приложения. В отличие от [analytics] здесь не
  /// хранится история: подписчик получает событие в момент отправки.
  static final _analyticsStreamCtrl =
      StreamController<AnalyticsEntry>.broadcast();
  static Stream<AnalyticsEntry> get analyticsStream =>
      _analyticsStreamCtrl.stream;

  /// Логи `Get.log` — что GetX пишет при создании/удалении инстансов и
  /// прочих операциях. Источник для отображения биндингов в истории
  /// навигации.
  static final getxLogs = DebugRingBuffer<GetxLogEntry>(maxSize: 300);

  static void pushLog(
    LogLevel level,
    String message, {
    String? stack,
    String? source,
  }) {
    if (!DebugPanelGate.isEnabled) return;
    logs.add(
      LogEntry(
        time: DateTime.now(),
        level: level,
        message: message,
        stackTrace: stack,
        source: source,
      ),
    );
  }

  static void pushAnalytics(AnalyticsEntry entry) {
    if (!DebugPanelGate.isEnabled) return;
    if (analytics.paused) return;
    analytics.add(entry);
    _analyticsStreamCtrl.add(entry);
  }

  static void pushGetxLog(String text, {bool isError = false}) {
    if (!DebugPanelGate.isEnabled) return;
    getxLogs.add(
      GetxLogEntry(time: DateTime.now(), text: text, isError: isError),
    );
  }
}
