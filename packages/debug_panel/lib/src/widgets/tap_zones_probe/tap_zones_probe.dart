import 'dart:async';

import 'package:debug_panel/src/controller.dart';
import 'package:debug_panel/src/infrastructure/debug_tap_miss.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';

part 'components/tap_zones_probe_painter.dart';

class TapZonesProbe extends StatefulWidget {
  const TapZonesProbe({required this.child, super.key});

  final Widget child;

  @override
  State<TapZonesProbe> createState() => _TapZonesProbeState();
}

class _TapZonesProbeState extends State<TapZonesProbe> {
  static const _maxTapDuration = Duration(milliseconds: 800);
  static const _seriesWindow = Duration(seconds: 1);
  static const _seriesRadius = 32.0;
  static const _seriesCount = 3;
  static const _markLifetime = Duration(milliseconds: 1200);

  final _downs = <int, ({Offset position, DateTime time, bool handled})>{};
  final _recent = <({Offset position, DateTime time})>[];
  final _marks = <({Offset position, bool handled})>[];
  bool _seriesReported = false;

  DebugPanelController get _ctrl => Get.find<DebugPanelController>();

  void _onDown(PointerDownEvent e) {
    if (_ctrl.isMenuOpen.value) return;
    _downs[e.pointer] = (
      position: e.position,
      time: DateTime.now(),
      handled: _hasTapHandler(e.position, e.viewId),
    );
  }

  void _onUp(PointerUpEvent e) {
    final down = _downs.remove(e.pointer);
    if (down == null) return;
    final now = DateTime.now();
    final isTap =
        (e.position - down.position).distance <= kTouchSlop &&
        now.difference(down.time) <= _maxTapDuration;
    if (isTap) _onTap(down.position, down.handled, now);
  }

  void _onCancel(PointerCancelEvent e) => _downs.remove(e.pointer);

  void _onTap(Offset position, bool handled, DateTime now) {
    _recent
      ..removeWhere((t) => now.difference(t.time) > _seriesWindow)
      ..add((position: position, time: now));
    final series = _recent
        .where((t) => (t.position - position).distance <= _seriesRadius)
        .length;
    if (series == 1) _seriesReported = false;
    if (series >= _seriesCount && !_seriesReported) {
      _seriesReported = true;
      _ctrl.addTapMiss(
        DebugTapMiss(
          position: position,
          route: Get.currentRoute,
          count: series,
        ),
      );
    } else if (!handled) {
      _ctrl.addTapMiss(
        DebugTapMiss(position: position, route: Get.currentRoute),
      );
    }

    final mark = (position: position, handled: handled);
    setState(() => _marks.add(mark));
    Timer(_markLifetime, () {
      if (mounted) setState(() => _marks.remove(mark));
    });
  }

  bool _hasTapHandler(Offset position, int viewId) {
    final boundary = context.findRenderObject();
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, position, viewId);
    for (final entry in result.path) {
      final target = entry.target;
      if (identical(target, boundary)) break;
      if (target is RenderSemanticsGestureHandler &&
          (target.onTap != null || target.onLongPress != null)) {
        return true;
      }
      if (target is RenderSemanticsAnnotations &&
          target.properties.onTap != null) {
        return true;
      }
      if (target is RenderEditable || target is PlatformViewRenderBox) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onDown,
      onPointerUp: _onUp,
      onPointerCancel: _onCancel,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          if (_marks.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _TapZonesProbePainter(List.of(_marks)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
