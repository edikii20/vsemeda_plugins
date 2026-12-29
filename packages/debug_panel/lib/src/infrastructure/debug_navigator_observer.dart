import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/infrastructure/debug_ring_buffer.dart';
import 'package:flutter/material.dart';

enum NavigationKind { push, pop, replace, remove }

class NavigationEntry {
  final DateTime time;
  final NavigationKind kind;
  final String? from;
  final String? to;
  final dynamic args;

  const NavigationEntry({
    required this.time,
    required this.kind,
    this.from,
    this.to,
    this.args,
  });
}

/// Дополнительный NavigatorObserver, регистрируется поверх `AppRouteObserver`.
/// Сохраняет историю последних переходов в [history]. Никак не влияет на
/// существующую навигацию.
class DebugNavigatorObserver extends NavigatorObserver {
  static final history = DebugRingBuffer<NavigationEntry>(maxSize: 50);

  void _push(NavigationKind kind, Route<dynamic>? to, Route<dynamic>? from) {
    if (!DebugPanelGate.isEnabled) return;
    // Не показываем переходы в/из дебаг-панели и её подэкранов.
    if (_isDebugRoute(to) || _isDebugRoute(from)) return;
    history.add(
      NavigationEntry(
        time: DateTime.now(),
        kind: kind,
        from: from?.settings.name,
        to: to?.settings.name,
        args: to?.settings.arguments,
      ),
    );
  }

  static bool _isDebugRoute(Route<dynamic>? r) {
    final name = r?.settings.name;
    return name != null && name.startsWith('_debug_');
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _push(NavigationKind.push, route, previousRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _push(NavigationKind.pop, previousRoute, route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _push(NavigationKind.replace, newRoute, oldRoute);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _push(NavigationKind.remove, previousRoute, route);
}
