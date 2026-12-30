import 'dart:async';
import 'dart:collection';

import 'package:analytics/src/analytics_system.dart';
import 'package:analytics/src/commerce_event.dart';
import 'package:flutter/foundation.dart';

typedef AnalyticsErrorCallback =
    void Function(String systemId, Object error, StackTrace stackTrace);

/// Что отправлено и каким системам. Нужно дебаг-панели.
typedef AnalyticsRecord = ({
  String name,
  AnalyticsParams params,
  Set<String> targets,
  bool isCommerce,
});

/// Раздаёт события системам, которые есть в этой сборке.
///
/// Каждая система живёт отдельно: медленный запуск, ошибка или отсутствие
/// настроек одной не влияют на другие. Пока система не запустилась, её события
/// ждут в очереди.
class AnalyticsHub {
  AnalyticsHub(
    List<AnalyticsSystem> systems, {
    required AnalyticsErrorCallback onError,
    this.onSent,
    Set<String> disabled = const {},
    List<Duration> retryDelays = const [
      Duration(seconds: 2),
      Duration(seconds: 10),
      Duration(seconds: 30),
    ],
    Duration startTimeout = const Duration(seconds: 30),
    int queueLimit = 500,
  }) : _channels = {
         for (final system in systems)
           system.id: _Channel(
             system,
             onError: (error, stackTrace) =>
                 onError(system.id, error, stackTrace),
             isEnabled: !disabled.contains(system.id),
             retryDelays: retryDelays,
             startTimeout: startTimeout,
             queueLimit: queueLimit,
           ),
       } {
    if (_channels.length != systems.length) {
      throw ArgumentError('У систем аналитики повторяется id');
    }
  }

  final Map<String, _Channel> _channels;

  /// Вызывается на каждое событие, даже если получателей у него не нашлось.
  final void Function(AnalyticsRecord record)? onSent;

  Iterable<AnalyticsSystem> get systems =>
      _channels.values.map((channel) => channel.system);

  /// Запускает включённые системы. Ждать результат не нужно.
  ///
  /// [only] запускает только перечисленные `id`: например, AppMetrica нужна
  /// раньше запроса на отслеживание, а остальные — после него.
  ///
  /// Повторный вызов, например при появлении сети, пробует запустить те,
  /// которые не запустились, и не трогает остальные.
  Future<void> start({Set<String>? only}) {
    final channels = _channels.entries
        .where((entry) => only == null || only.contains(entry.key))
        .map((entry) => entry.value..isStartRequested = true);
    return Future.wait(channels.map((channel) => channel.start()).toList());
  }

  /// Ждёт первую попытку запуска. `false`, если система не запустилась,
  /// выключена, не настроена или её нет в сборке.
  Future<bool> whenStarted(String systemId) async =>
      await _channels[systemId]?.firstAttempt ?? false;

  bool isEnabled(String systemId) => _channels[systemId]?.isEnabled ?? false;

  /// Выключенная система не получает событий, а ждавшие в очереди удаляются.
  /// Уже запущенный SDK продолжает работать до перезапуска приложения.
  void setEnabled(String systemId, {required bool value}) {
    final channel = _channels[systemId];
    if (channel == null) return;
    channel.isEnabled = value;
    if (value && channel.isStartRequested) unawaited(channel.start());
  }

  /// [to] — `id` получателей. Получатель, которого нет в этой сборке,
  /// пропускается.
  void send(String name, AnalyticsParams params, {required Set<String> to}) {
    final body = Map<String, Object?>.unmodifiable(params);
    _record(
      name,
      body,
      _dispatch<SendsEvents>((system) => system.send(name, body), to: to),
    );
  }

  void reportCommerce(CommerceEvent event) => _record(
    '${event.runtimeType}',
    const {},
    _dispatch<TracksCommerce>((system) => system.reportCommerce(event)),
    isCommerce: true,
  );

  void setUser(String id) => _record('setUser', {
    'id': id,
  }, _dispatch<TracksUser>((system) => system.setUser(id)));

  void setProfile({String? city, DateTime? birthDate}) => _record(
    'setProfile',
    {'city': ?city, 'birthDate': ?birthDate?.toIso8601String()},
    _dispatch<TracksProfile>(
      (system) => system.setProfile(city: city, birthDate: birthDate),
    ),
  );

  void reportError(FlutterErrorDetails details, {required bool isFatal}) =>
      _record(
        'error',
        {'error': details.exceptionAsString(), 'isFatal': isFatal},
        _dispatch<TracksErrors>(
          (system) => system.reportError(details, isFatal: isFatal),
        ),
      );

  void reportErrorGroup(
    String groupId, {
    required String message,
    StackTrace? stackTrace,
  }) => _record(
    groupId,
    {'message': message},
    _dispatch<TracksErrors>(
      (system) => system.reportErrorGroup(
        groupId,
        message: message,
        stackTrace: stackTrace,
      ),
    ),
  );

  void reportAppOpen(String deeplink) => _record('appOpen', {
    'deeplink': deeplink,
  }, _dispatch<TracksAppOpens>((system) => system.reportAppOpen(deeplink)));

  /// Передаёт источник установки от системы [source] тем, кто его учитывает.
  void reportAttribution(String source, AnalyticsParams data) => _record(
    'attribution',
    data,
    _dispatch<TracksAttribution>(
      (system) => system.reportAttribution(source, data),
    ),
  );

  /// Сообщает системам, что разрешение на пуши могло измениться.
  void refreshPushPermission() => _dispatch<TracksPushPermission>(
    (system) => system.refreshPushPermission(),
  );

  void _record(
    String name,
    AnalyticsParams params,
    Set<String> targets, {
    bool isCommerce = false,
  }) => onSent?.call((
    name: name,
    params: params,
    targets: targets,
    isCommerce: isCommerce,
  ));

  Set<String> _dispatch<T extends AnalyticsSystem>(
    Future<void> Function(T system) call, {
    Set<String>? to,
  }) {
    final targets = <String>{};
    for (final MapEntry(key: id, value: channel) in _channels.entries) {
      final system = channel.system;
      if (system is! T || !channel.isAvailable) continue;
      if (to != null && !to.contains(id)) continue;
      targets.add(id);
      channel.add(() => call(system));
    }
    return targets;
  }
}

class _Channel {
  _Channel(
    this.system, {
    required this.onError,
    required bool isEnabled,
    required this.retryDelays,
    required this.startTimeout,
    required this.queueLimit,
  }) : _isEnabled = isEnabled,
       _isConfigured = system.missingSettings.isEmpty;

  final AnalyticsSystem system;
  final void Function(Object error, StackTrace stackTrace) onError;
  final List<Duration> retryDelays;
  final Duration startTimeout;
  final int queueLimit;

  final bool _isConfigured;
  final _queue = Queue<Future<void> Function()>();
  final _firstAttempt = Completer<bool>();
  bool isStartRequested = false;
  bool _isReady = false;
  bool _isOverflowReported = false;
  bool _isEnabled;
  Future<void>? _starting;

  bool get isEnabled => _isEnabled;

  set isEnabled(bool value) {
    _isEnabled = value;
    if (!value) _queue.clear();
  }

  bool get isAvailable => _isEnabled && _isConfigured;

  Future<bool> get firstAttempt =>
      isAvailable ? _firstAttempt.future : Future.value(_isReady);

  Future<void> start() async {
    if (_isReady || !isAvailable) return;
    await (_starting ??= _start().whenComplete(() => _starting = null));
  }

  Future<void> _start() async {
    for (var attempt = 0; ; attempt++) {
      try {
        await system.start().timeout(startTimeout);
        _isReady = true;
        _completeFirstAttempt();
        while (_queue.isNotEmpty) {
          _run(_queue.removeFirst());
        }
        return;
      } on Object catch (error, stackTrace) {
        _completeFirstAttempt();
        onError(error, stackTrace);
      }
      if (attempt >= retryDelays.length) return;
      await Future<void>.delayed(retryDelays[attempt]);
      if (!_isEnabled) return;
    }
  }

  void _completeFirstAttempt() {
    if (!_firstAttempt.isCompleted) _firstAttempt.complete(_isReady);
  }

  void add(Future<void> Function() call) {
    if (_isReady) return _run(call);
    _queue.add(call);
    if (_queue.length <= queueLimit) return;
    _queue.removeFirst();
    if (_isOverflowReported) return;
    _isOverflowReported = true;
    onError(
      StateError('Очередь аналитики переполнена, старые события удаляются'),
      StackTrace.current,
    );
  }

  void _run(Future<void> Function() call) =>
      unawaited(Future.sync(call).catchError(onError));
}
