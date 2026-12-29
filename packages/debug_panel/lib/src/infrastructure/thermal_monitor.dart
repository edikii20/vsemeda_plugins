import 'dart:async';

import 'package:debug_panel/src/infrastructure/debug_navigator_observer.dart';
import 'package:debug_panel/src/infrastructure/debug_ring_buffer.dart';
import 'package:flutter/services.dart';

enum ThermalLevel { unknown, normal, elevated, high, critical }

class ThermalSnapshot {
  const ThermalSnapshot({
    this.isSupported = true,
    this.state,
    this.level = ThermalLevel.unknown,
    this.cpuPercent,
    this.cpuHistory = const [],
    this.headroom,
    this.batteryTemperature,
    this.batteryLevel,
    this.charging,
    this.lowPowerMode,
    this.cores,
  });

  final bool isSupported;
  final String? state;
  final ThermalLevel level;
  final double? cpuPercent;
  final List<double> cpuHistory;
  final double? headroom;
  final double? batteryTemperature;
  final int? batteryLevel;
  final bool? charging;
  final bool? lowPowerMode;
  final int? cores;

  String get levelLabel => _stateLabels[state] ?? '—';

  static const _stateLabels = {
    'nominal': 'норма',
    'fair': 'тёплый',
    'serious': 'горячий',
    'critical': 'критично',
    'none': 'норма',
    'light': 'лёгкий',
    'moderate': 'умеренный',
    'severe': 'сильный',
    'emergency': 'аварийный',
    'shutdown': 'отключение',
  };
}

class ThermalChange {
  const ThermalChange({
    required this.time,
    required this.from,
    required this.to,
    required this.level,
    this.route,
    this.cpuPercent,
    this.batteryTemperature,
  });

  final DateTime time;
  final String from;
  final String to;
  final ThermalLevel level;
  final String? route;
  final double? cpuPercent;
  final double? batteryTemperature;
}

class ThermalMonitor {
  ThermalMonitor({
    this.interval = const Duration(seconds: 2),
    this.historySize = 60,
  });

  static const _channel = MethodChannel('debug_panel/thermal');
  static const _androidStatuses = [
    'none',
    'light',
    'moderate',
    'severe',
    'critical',
    'emergency',
    'shutdown',
  ];

  final Duration interval;
  final int historySize;
  final changes = DebugRingBuffer<ThermalChange>(maxSize: 50);

  late final _controller = StreamController<ThermalSnapshot>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );
  final _clock = Stopwatch();
  Timer? _timer;
  ThermalSnapshot _current = const ThermalSnapshot();
  double? _lastCpuMs;
  double? _lastSampleMs;
  double? _headroom;

  Stream<ThermalSnapshot> get stream => _controller.stream;
  ThermalSnapshot get current => _current;
  bool get isRunning => _timer != null;

  void _start() {
    _clock.start();
    unawaited(_sample());
    _timer = Timer.periodic(interval, (_) => unawaited(_sample()));
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _lastCpuMs = null;
    _lastSampleMs = null;
    _headroom = null;
    _current = const ThermalSnapshot();
  }

  Future<void> _sample() async {
    final Map<String, dynamic>? data;
    try {
      data = await _channel.invokeMapMethod<String, dynamic>('snapshot');
    } on MissingPluginException {
      _publish(const ThermalSnapshot(isSupported: false));
      _stop();
      return;
    } on PlatformException {
      return;
    }
    if (data == null || !isRunning) return;

    final cpuMs = (data['cpuTimeMs'] as num?)?.toDouble();
    final nowMs =
        (data['uptimeMs'] as num?)?.toDouble() ??
        _clock.elapsedMilliseconds.toDouble();
    double? cpuPercent;
    final lastCpuMs = _lastCpuMs;
    final lastSampleMs = _lastSampleMs;
    if (cpuMs != null &&
        lastCpuMs != null &&
        lastSampleMs != null &&
        nowMs > lastSampleMs) {
      cpuPercent = ((cpuMs - lastCpuMs) / (nowMs - lastSampleMs) * 100)
          .clamp(0, double.infinity)
          .toDouble();
    }
    _lastCpuMs = cpuMs;
    _lastSampleMs = nowMs;

    final headroom = (data['headroom'] as num?)?.toDouble();
    if (headroom != null) _headroom = headroom;

    final state = _stateOf(data);
    final history = [..._current.cpuHistory, ?cpuPercent];
    if (history.length > historySize) {
      history.removeRange(0, history.length - historySize);
    }

    final snapshot = ThermalSnapshot(
      state: state,
      level: _levelOf(state),
      cpuPercent: cpuPercent ?? _current.cpuPercent,
      cpuHistory: List.unmodifiable(history),
      headroom: _headroom,
      batteryTemperature: (data['batteryTemperature'] as num?)?.toDouble(),
      batteryLevel: (data['batteryLevel'] as num?)?.toInt(),
      charging: data['charging'] as bool?,
      lowPowerMode: data['lowPowerMode'] as bool?,
      cores: (data['cores'] as num?)?.toInt(),
    );
    _recordChange(snapshot);
    _publish(snapshot);
  }

  void _publish(ThermalSnapshot snapshot) {
    _current = snapshot;
    if (!_controller.isClosed) _controller.add(snapshot);
  }

  void _recordChange(ThermalSnapshot next) {
    final from = _current.state;
    final to = next.state;
    if (from == null || to == null || from == to) return;
    final route = DebugNavigatorObserver.history.value.lastOrNull?.to;
    changes.add(
      ThermalChange(
        time: DateTime.now(),
        from: _current.levelLabel,
        to: next.levelLabel,
        level: next.level,
        route: route,
        cpuPercent: next.cpuPercent,
        batteryTemperature: next.batteryTemperature,
      ),
    );
  }

  String? _stateOf(Map<String, dynamic> data) {
    final ios = data['thermalState'] as String?;
    if (ios != null) return ios;
    final status = (data['thermalStatus'] as num?)?.toInt();
    if (status == null || status < 0 || status >= _androidStatuses.length) {
      return null;
    }
    return _androidStatuses[status];
  }

  ThermalLevel _levelOf(String? state) => switch (state) {
    'nominal' || 'none' => ThermalLevel.normal,
    'fair' || 'light' || 'moderate' => ThermalLevel.elevated,
    'serious' || 'severe' => ThermalLevel.high,
    'critical' || 'emergency' || 'shutdown' => ThermalLevel.critical,
    _ => ThermalLevel.unknown,
  };
}

class DebugThermal {
  DebugThermal._();

  static final ThermalMonitor instance = ThermalMonitor();
}
