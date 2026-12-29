import 'package:debug_panel/src/controller.dart';
import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:debug_panel/src/gate.dart';
import 'package:get/get.dart';

// ── Публичный API ────────────────────────────────────────────────────────
export 'package:debug_panel/src/debug_panel_host.dart';
export 'package:debug_panel/src/gate.dart' show DebugPanelGate;
export 'package:debug_panel/src/infrastructure/debug_asset_changelog.dart';
// Инфраструктура, в которую приложение пушит данные / вешает перехватчики.
export 'package:debug_panel/src/infrastructure/debug_buffers.dart';
export 'package:debug_panel/src/infrastructure/debug_deeplink_recorder.dart';
export 'package:debug_panel/src/infrastructure/debug_navigator_observer.dart';
export 'package:debug_panel/src/infrastructure/debug_network_fault_interceptor.dart';
export 'package:debug_panel/src/infrastructure/debug_network_interceptor.dart';
export 'package:debug_panel/src/overlay.dart';

/// Точка входа для интеграции debug-панели.
///
/// Использование:
/// 1. В самом начале `main()` (после загрузки конфигурации, до регистрации
///    сервисов, которые спрашивают [isEnabled]) вызвать
///    `DebugPanel.configure(MyDebugHost())`.
/// 2. После инициализации DI/GetX вызвать `DebugPanel.init()` — контроллер
///    регистрируется только если [isEnabled] == true.
/// 3. В `GetMaterialApp.builder` обернуть child в `DebugPanelOverlay`, а в
///    `navigatorObservers` добавить `DebugNavigatorObserver()`.
abstract class DebugPanel {
  /// Подключить хост-адаптер. Можно (и нужно) вызывать очень рано — до
  /// [init]: [isEnabled] и все секции читают host именно отсюда.
  static void configure(DebugPanelHost host) {
    DebugPanelGate.host = host;
  }

  /// Текущий подключённый хост (null, если [configure] ещё не вызывали).
  static DebugPanelHost? get host => DebugPanelGate.host;

  /// Зарегистрировать контроллер FAB.
  static void init() {
    if (!DebugPanelGate.isEnabled) return;
    if (Get.isRegistered<DebugPanelController>()) return;
    Get.put<DebugPanelController>(DebugPanelController(), permanent: true);
  }

  static bool get isEnabled => DebugPanelGate.isEnabled;

  static void open() {
    if (!DebugPanelGate.isEnabled) return;
    if (!Get.isRegistered<DebugPanelController>()) return;
    Get.find<DebugPanelController>().openMenu();
  }

  static void hideFab() {
    if (!Get.isRegistered<DebugPanelController>()) return;
    Get.find<DebugPanelController>().hideFab();
  }

  static void showFab() {
    if (!Get.isRegistered<DebugPanelController>()) return;
    Get.find<DebugPanelController>().showFab();
  }
}
