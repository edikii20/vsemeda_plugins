import 'package:debug_panel/src/dialog.dart';
import 'package:debug_panel/src/infrastructure/debug_tap_miss.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:get/get.dart';

class DebugPanelController extends GetxController {
  static DebugPanelController get to => Get.find<DebugPanelController>();

  final fabOffset = Rx<Offset>(const Offset(16, 240));
  final isFabVisible = RxBool(true);
  final isMenuOpen = RxBool(false);

  /// Когда true — FAB разворачивается в пилюлю с живым FPS / avg-frame.
  /// Состояние не персистится — это per-session флаг.
  final showFpsInFab = RxBool(false);
  void toggleFpsInFab() => showFpsInFab.toggle();

  final showThermalInFab = RxBool(false);
  void toggleThermalInFab() => showThermalInFab.toggle();

  /// Когда true — поверх приложения показываются realtime-тосты отправленных
  /// аналитических событий (стопкой, как пуши). Per-session флаг.
  final showRealtimeAnalytics = RxBool(false);
  void toggleRealtimeAnalytics() => showRealtimeAnalytics.toggle();

  final realtimeInspectors = RxSet<String>();
  void toggleRealtimeInspector(String title) =>
      realtimeInspectors.contains(title)
      ? realtimeInspectors.remove(title)
      : realtimeInspectors.add(title);

  // ── Инструменты отладки UI (per-session) ─────────────────────────────

  /// Множитель замедления анимаций (`timeDilation`). 1.0 — обычная скорость.
  final animationScale = RxDouble(1.0);
  void setAnimationScale(double v) {
    animationScale.value = v;
    timeDilation = v;
  }

  /// Подсветка касаний поверх приложения (для демо/скринкастов багов).
  final showTouches = RxBool(false);
  void toggleTouches() => showTouches.toggle();

  /// Системный Performance overlay (UI/raster бары от движка).
  final showPerformanceOverlay = RxBool(false);
  void togglePerformanceOverlay() => showPerformanceOverlay.toggle();

  final _showTapZones = RxBool(false);
  bool get showTapZones => _showTapZones.value;
  void toggleTapZones() => _showTapZones.toggle();

  static const _tapMissesLimit = 30;
  final _tapMisses = RxList<DebugTapMiss>();
  List<DebugTapMiss> get tapMisses => _tapMisses;

  void addTapMiss(DebugTapMiss miss) {
    _tapMisses.insert(0, miss);
    if (_tapMisses.length > _tapMissesLimit) _tapMisses.removeLast();
  }

  void clearTapMisses() => _tapMisses.clear();

  void hideFab() => isFabVisible.value = false;
  void showFab() => isFabVisible.value = true;

  void moveFab(Offset delta) {
    fabOffset.value = fabOffset.value + delta;
  }

  void clampFab(Size screen, Size fab) {
    final x = fabOffset.value.dx.clamp(0.0, screen.width - fab.width);
    final y = fabOffset.value.dy.clamp(0.0, screen.height - fab.height);
    fabOffset.value = Offset(x, y);
  }

  Future<void> openMenu({String? initialGroup}) async {
    if (isMenuOpen.value) return;
    isMenuOpen.value = true;
    await Get.dialog<void>(
      DebugPanelDialog(initialGroup: initialGroup),
      barrierColor: Colors.transparent,
      useSafeArea: false,
      name: '_debug_menu',
    );
    isMenuOpen.value = false;
  }
}
