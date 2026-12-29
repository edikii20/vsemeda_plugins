import 'package:debug_panel/src/controller.dart';
import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/infrastructure/debug_network_faults.dart';
import 'package:debug_panel/src/infrastructure/fps_monitor.dart';
import 'package:debug_panel/src/infrastructure/thermal_monitor.dart';
import 'package:debug_panel/src/widgets/fps_panel.dart' show formatMs, fpsColor;
import 'package:debug_panel/src/widgets/realtime_toasts_overlay.dart';
import 'package:debug_panel/src/widgets/tap_zones_probe/tap_zones_probe.dart';
import 'package:debug_panel/src/widgets/thermal_panel.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

const double _fabSize = 44;
// Когда FAB разворачивается в HUD-пилюлю — этим размером расширяется по
// ширине; высота слегка увеличена для двух строк (FPS + avg).
const double _hudBaseWidth = 44;
const double _hudFpsWidth = 88;
const double _hudThermalWidth = 104;
const double _hudGap = 8;
const double _hudHeight = 48;

/// Оборачивает child и в dev/stage сборках поверх него рисует draggable FAB
/// для открытия Debug-меню. В prod (`ENV=prod`, без `--dart-define=DEBUG_MENU`)
/// возвращает child без обёртки.
class DebugPanelOverlay extends StatelessWidget {
  final Widget child;
  const DebugPanelOverlay({required this.child, super.key});

  @override
  Widget build(BuildContext context) {
    if (!DebugPanelGate.isEnabled) return child;
    return Stack(
      children: [
        _DebugAppWrapper(child: child),
        const _PerformanceOverlayLayer(),
        const RealtimeToastsOverlay(),
        const _DebugFab(),
      ],
    );
  }
}

/// Оборачивает приложение отладочными оверлеями, которые должны быть частью
/// дерева приложения (подсветка касаний). Реагирует на флаги контроллера.
///
/// Само приложение держим под стабильным [GlobalKey] (`KeyedSubtree`), чтобы
/// включение/выключение обёрток переносило поддерево целиком, без пересоздания
/// (иначе сбросился бы стек навигации и состояние экранов).
class _DebugAppWrapper extends StatefulWidget {
  final Widget child;
  const _DebugAppWrapper({required this.child});

  @override
  State<_DebugAppWrapper> createState() => _DebugAppWrapperState();
}

class _DebugAppWrapperState extends State<_DebugAppWrapper> {
  final _appKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final app = KeyedSubtree(key: _appKey, child: widget.child);
    if (!Get.isRegistered<DebugPanelController>()) return app;
    final ctrl = Get.find<DebugPanelController>();
    return Obx(() {
      Widget w = app;
      if (ctrl.showTouches.value) w = _TouchIndicator(child: w);
      if (ctrl.showTapZones) w = TapZonesProbe(child: w);
      return w;
    });
  }
}

/// Системный Performance overlay (UI/raster бары движка) поверх приложения.
class _PerformanceOverlayLayer extends StatelessWidget {
  const _PerformanceOverlayLayer();

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<DebugPanelController>()) {
      return const SizedBox.shrink();
    }
    final ctrl = Get.find<DebugPanelController>();
    final topInset = MediaQuery.paddingOf(context).top;
    return Obx(() {
      if (!ctrl.showPerformanceOverlay.value) return const SizedBox.shrink();
      return Positioned(
        left: 0,
        right: 0,
        top: topInset,
        child: IgnorePointer(
          child: SizedBox(height: 94, child: PerformanceOverlay.allEnabled()),
        ),
      );
    });
  }
}

/// Рисует круги под активными касаниями. Не перехватывает события
/// (translucent + IgnorePointer у слоя отрисовки).
class _TouchIndicator extends StatefulWidget {
  final Widget child;
  const _TouchIndicator({required this.child});

  @override
  State<_TouchIndicator> createState() => _TouchIndicatorState();
}

class _TouchIndicatorState extends State<_TouchIndicator> {
  final Map<int, Offset> _pointers = {};

  void _set(int id, Offset p) => setState(() => _pointers[id] = p);
  void _remove(int id) => setState(() => _pointers.remove(id));

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => _set(e.pointer, e.position),
      onPointerMove: (e) => _set(e.pointer, e.position),
      onPointerUp: (e) => _remove(e.pointer),
      onPointerCancel: (e) => _remove(e.pointer),
      child: Stack(
        children: [
          widget.child,
          if (_pointers.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _TouchPainter(_pointers.values.toList()),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TouchPainter extends CustomPainter {
  final List<Offset> points;
  _TouchPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = const Color(0x3AA48BFF);
    final stroke = Paint()
      ..color = const Color(0xE6A48BFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final p in points) {
      canvas
        ..drawCircle(p, 26, fill)
        ..drawCircle(p, 26, stroke);
    }
  }

  @override
  bool shouldRepaint(_TouchPainter old) => true;
}

class _DebugFab extends StatefulWidget {
  const _DebugFab();

  @override
  State<_DebugFab> createState() => _DebugFabState();
}

class _DebugFabState extends State<_DebugFab> {
  Offset _position = const Offset(16, 120);

  void _onPanUpdate(DragUpdateDetails d, Size screen, Size fab) {
    setState(() {
      // _position трактуется как (right, bottom) → инвертируем дельту жеста:
      // палец вправо/вниз = right/bottom УМЕНЬШАЕТСЯ.
      final nx = (_position.dx - d.delta.dx).clamp(
        0.0,
        screen.width - fab.width,
      );
      final ny = (_position.dy - d.delta.dy).clamp(
        0.0,
        screen.height - fab.height,
      );
      _position = Offset(nx, ny);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.isRegistered<DebugPanelController>()
        ? Get.find<DebugPanelController>()
        : null;
    if (ctrl == null) return const SizedBox.shrink();
    final screen = MediaQuery.sizeOf(context);

    return Positioned(
      right: _position.dx,
      bottom: _position.dy,
      child: Obx(() {
        if (!ctrl.isFabVisible.value || ctrl.isMenuOpen.value) {
          return const SizedBox.shrink();
        }
        final showFps = ctrl.showFpsInFab.value;
        final showThermal = ctrl.showThermalInFab.value;
        final showHud = showFps || showThermal;
        final fabSize = showHud
            ? Size(
                _hudBaseWidth +
                    (showFps ? _hudFpsWidth : 0) +
                    (showFps && showThermal ? _hudGap : 0) +
                    (showThermal ? _hudThermalWidth : 0),
                _hudHeight,
              )
            : const Size(_fabSize, _fabSize);
        return GestureDetector(
          onTap: ctrl.openMenu,
          onLongPress: ctrl.hideFab,
          onPanUpdate: (d) => _onPanUpdate(d, screen, fabSize),
          child: Material(
            color: Colors.transparent,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInOut,
              width: fabSize.width,
              height: fabSize.height,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(showHud ? 12 : 22),
                border: DebugNetworkFaults.isActive
                    ? Border.all(color: Colors.orangeAccent, width: 2)
                    : Border.all(color: Colors.white24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: showHud
                  ? _FabHud(showFps: showFps, showThermal: showThermal)
                  : const _FabIcon(),
            ),
          ),
        );
      }),
    );
  }
}

class _FabIcon extends StatelessWidget {
  const _FabIcon();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(Icons.bug_report, color: Colors.white, size: 22),
    );
  }
}

class _FabHud extends StatelessWidget {
  const _FabHud({required this.showFps, required this.showThermal});

  final bool showFps;
  final bool showThermal;

  @override
  Widget build(BuildContext context) {
    return OverflowBox(
      alignment: Alignment.centerLeft,
      minWidth: 0,
      maxWidth: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.bug_report, color: Colors.white70, size: 16),
            const SizedBox(width: 8),
            if (showFps) const SizedBox(width: _hudFpsWidth, child: _FpsHud()),
            if (showFps && showThermal) const SizedBox(width: _hudGap),
            if (showThermal)
              const SizedBox(width: _hudThermalWidth, child: _ThermalHud()),
          ],
        ),
      ),
    );
  }
}

class _HudMetric extends StatelessWidget {
  const _HudMetric({
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1.05,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 9,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FpsHud extends StatelessWidget {
  const _FpsHud();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<FpsSnapshot>(
      stream: DebugFps.instance.stream,
      initialData: DebugFps.instance.current,
      builder: (context, snap) {
        final s = snap.data ?? DebugFps.instance.current;
        final fps = s.fps;
        return _HudMetric(
          color: fpsColor(s),
          title: fps == null ? 'простой' : '${fps.toStringAsFixed(0)} fps',
          subtitle: 'кадр ${formatMs(s.worstFrameMs)}',
        );
      },
    );
  }
}

class _ThermalHud extends StatelessWidget {
  const _ThermalHud();

  @override
  Widget build(BuildContext context) {
    final monitor = DebugThermal.instance;
    return StreamBuilder<ThermalSnapshot>(
      stream: monitor.stream,
      initialData: monitor.current,
      builder: (context, snap) {
        final s = snap.data ?? monitor.current;
        if (!s.isSupported) {
          return const _HudMetric(
            color: Colors.white54,
            title: 'нет данных',
            subtitle: 'пересоберите',
          );
        }
        return _HudMetric(
          color: thermalColor(s.level),
          title: 'CPU ${formatCpu(s.cpuPercent)}',
          subtitle: [
            s.levelLabel,
            if (s.batteryTemperature != null)
              formatTemperature(s.batteryTemperature),
          ].join(' · '),
        );
      },
    );
  }
}
