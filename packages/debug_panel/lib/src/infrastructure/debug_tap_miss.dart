import 'dart:ui';

class DebugTapMiss {
  DebugTapMiss({required this.position, required this.route, this.count = 1})
    : time = DateTime.now();

  final Offset position;
  final String route;
  final int count;
  final DateTime time;

  bool get isSeries => count > 1;
}
