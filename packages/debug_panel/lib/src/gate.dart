import 'package:debug_panel/src/debug_panel_host.dart';

/// Решает, доступна ли панель в текущем билде.
///
/// Включается, если:
/// - билд собран с `--dart-define=DEBUG_MENU=true`, **или**
/// - подключённый [DebugPanelHost.enabled] вернул `true` (обычно dev/stage).
///
/// Гейт не зависит от `DebugPanel.init()` — он читает host, установленный
/// через `DebugPanel.configure()` в самом начале `main()`. Это важно, потому
/// что `isEnabled` спрашивают очень рано (при сборке dio-интерсепторов,
/// регистрации remote-config и т.п.). В prod-сборке без флага все ветки —
/// no-op, а tree-shaker их дропает.
abstract class DebugPanelGate {
  static const bool _compileTimeOverride = bool.fromEnvironment('DEBUG_MENU');

  /// Устанавливается из `DebugPanel.configure(host)`.
  static DebugPanelHost? host;

  static bool get isEnabled {
    if (_compileTimeOverride) return true;
    return host?.enabled ?? false;
  }

  static String get currentEnv => host?.appInfo.env.toLowerCase() ?? 'unknown';
}
