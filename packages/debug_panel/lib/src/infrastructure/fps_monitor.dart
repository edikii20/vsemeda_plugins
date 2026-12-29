import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

class FrameCost {
  const FrameCost({
    required this.buildMs,
    required this.rasterMs,
    required this.vsyncUs,
  });

  final double buildMs;
  final double rasterMs;
  final int vsyncUs;

  double get worstMs => math.max(buildMs, rasterMs);
}

class FpsSnapshot {
  const FpsSnapshot({this.fps, this.refreshRate = 60, this.frames = const []});

  final double? fps;
  final double refreshRate;
  final List<FrameCost> frames;

  static const isDebugBuild = kDebugMode;

  bool get isIdle => fps == null;
  double get budgetMs => 1000 / refreshRate;

  double? get avgBuildMs => _average((f) => f.buildMs);
  double? get avgRasterMs => _average((f) => f.rasterMs);
  double? get worstFrameMs =>
      frames.isEmpty ? null : frames.map((f) => f.worstMs).reduce(math.max);
  int get jankyFrameCount => frames.where((f) => f.worstMs > budgetMs).length;

  double? _average(double Function(FrameCost) pick) => frames.isEmpty
      ? null
      : frames.map(pick).reduce((a, b) => a + b) / frames.length;
}

class FpsMonitor {
  FpsMonitor({this.historySize = 60});

  static const _activeGapUs = 100000;
  static const _windowUs = 1000000;
  static const _minActiveIntervals = 5;
  static const _idleAfter = Duration(milliseconds: 1500);
  static const _publishInterval = Duration(milliseconds: 500);

  final int historySize;

  late final _controller = StreamController<FpsSnapshot>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );
  final _sinceFrame = Stopwatch();
  final _frames = <FrameCost>[];
  Timer? _ticker;
  FpsSnapshot _current = const FpsSnapshot();
  FpsSnapshot? _published;

  Stream<FpsSnapshot> get stream => _controller.stream;
  FpsSnapshot get current => _current;

  void _start() {
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _ticker = Timer.periodic(_publishInterval, (_) => _publish());
  }

  void _stop() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _ticker?.cancel();
    _ticker = null;
    _frames.clear();
    _sinceFrame
      ..stop()
      ..reset();
    _current = const FpsSnapshot();
    _published = null;
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final timing in timings) {
      _frames.add(
        FrameCost(
          buildMs: timing.buildDuration.inMicroseconds / 1000,
          rasterMs: timing.rasterDuration.inMicroseconds / 1000,
          vsyncUs: timing.timestampInMicroseconds(FramePhase.vsyncStart),
        ),
      );
    }
    if (_frames.length > historySize) {
      _frames.removeRange(0, _frames.length - historySize);
    }
    _sinceFrame
      ..reset()
      ..start();
  }

  void _publish() {
    final refreshRate = _refreshRate();
    final isStale = !_sinceFrame.isRunning || _sinceFrame.elapsed > _idleAfter;
    final next = FpsSnapshot(
      fps: isStale ? null : _activeFps(refreshRate),
      refreshRate: refreshRate,
      frames: List.unmodifiable(_frames),
    );
    _current = next;
    if (_controller.isClosed || _sameAsPublished(next)) return;
    _published = next;
    _controller.add(next);
  }

  double? _activeFps(double refreshRate) {
    if (_frames.length < 2) return null;
    final latest = _frames.last.vsyncUs;
    final intervals = <int>[];
    for (var i = _frames.length - 1; i > 0; i--) {
      if (latest - _frames[i].vsyncUs > _windowUs) break;
      final gap = _frames[i].vsyncUs - _frames[i - 1].vsyncUs;
      if (gap > 0 && gap <= _activeGapUs) intervals.add(gap);
    }
    if (intervals.length < _minActiveIntervals) return null;
    final meanUs = intervals.reduce((a, b) => a + b) / intervals.length;
    return math.min(1e6 / meanUs, refreshRate);
  }

  double _refreshRate() {
    final displays = PlatformDispatcher.instance.displays;
    final rate = displays.isEmpty ? 0.0 : displays.first.refreshRate;
    return rate > 0 ? rate : 60;
  }

  bool _sameAsPublished(FpsSnapshot next) {
    final published = _published;
    if (published == null) return false;
    String? shown(double? ms) => ms?.toStringAsFixed(1);
    return published.fps?.round() == next.fps?.round() &&
        published.jankyFrameCount == next.jankyFrameCount &&
        published.frames.length == next.frames.length &&
        shown(published.worstFrameMs) == shown(next.worstFrameMs) &&
        shown(published.avgBuildMs) == shown(next.avgBuildMs) &&
        shown(published.avgRasterMs) == shown(next.avgRasterMs);
  }
}

class DebugFps {
  DebugFps._();

  static final FpsMonitor instance = FpsMonitor();
}
