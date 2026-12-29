import 'package:flutter/material.dart';

/// Оборачивает баннер, закреплённый сверху, чтобы его можно было смахнуть
/// вверх, влево или вправо (свайп вниз намеренно не поддержан — конфликтует с
/// местом покоя баннера).
///
/// Пока пользователь тянет — child следует за пальцем. На отпускании:
///   * если жест прошёл порог по расстоянию или скорости — баннер улетает в
///     доминирующем направлении и вызывается [onDismiss];
///   * иначе пружиной возвращается на место.
///
/// Логика повторяет `SwipeDismissWrapper` основного приложения; вынесена в
/// сам пакет, т.к. debug_panel — standalone и не зависит от приложения.
class SwipeDismissWrapper extends StatefulWidget {
  /// Расстояние (лог. пиксели), после которого отпускание считается дисмиссом.
  static const double _distanceThreshold = 80;

  /// Скорость (лог. пиксели/сек), после которой отпускание считается дисмиссом
  /// независимо от пройденного расстояния.
  static const double _velocityThreshold = 800;

  /// Насколько далеко баннер улетает перед закрытием.
  static const double _flyAwayDistance = 600;

  final Widget child;
  final VoidCallback onDismiss;

  const SwipeDismissWrapper({
    required this.child,
    required this.onDismiss,
    super.key,
  });

  @override
  State<SwipeDismissWrapper> createState() => _SwipeDismissWrapperState();
}

class _SwipeDismissWrapperState extends State<SwipeDismissWrapper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Offset _dragOffset = Offset.zero;
  Offset _animationStart = Offset.zero;
  Offset _animationEnd = Offset.zero;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 220),
        )..addListener(() {
          setState(() {
            _dragOffset =
                Offset.lerp(
                  _animationStart,
                  _animationEnd,
                  _controller.value,
                ) ??
                Offset.zero;
          });
        });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onPanStart(DragStartDetails _) {
    if (_dismissing) return;
    _controller.stop();
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_dismissing) return;
    setState(() {
      final next = _dragOffset + details.delta;
      // Ограничиваем движение вниз — баннер тянется только вверх/влево/вправо.
      _dragOffset = Offset(next.dx, next.dy > 0 ? 0 : next.dy);
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (_dismissing) return;
    final velocity = details.velocity.pixelsPerSecond;
    final dx = _dragOffset.dx;
    final dy = _dragOffset.dy;

    final passedByDistance =
        dx.abs() >= SwipeDismissWrapper._distanceThreshold ||
        -dy >= SwipeDismissWrapper._distanceThreshold;
    final passedByVelocity =
        velocity.dx.abs() >= SwipeDismissWrapper._velocityThreshold ||
        -velocity.dy >= SwipeDismissWrapper._velocityThreshold;

    if (!passedByDistance && !passedByVelocity) {
      _animateTo(Offset.zero);
      return;
    }

    final flyAway = _resolveFlyAway(dx: dx, dy: dy, velocity: velocity);
    _dismissing = true;
    _animateTo(flyAway, then: widget.onDismiss);
  }

  /// Выбирает доминирующую ось движения и целевой offset за пределами экрана.
  Offset _resolveFlyAway({
    required double dx,
    required double dy,
    required Offset velocity,
  }) {
    final upMagnitude = (-dy).clamp(0, double.infinity) + (-velocity.dy) * 0.1;
    final leftMagnitude =
        (-dx).clamp(0, double.infinity) + (-velocity.dx) * 0.1;
    final rightMagnitude = dx.clamp(0, double.infinity) + velocity.dx * 0.1;

    if (upMagnitude >= leftMagnitude && upMagnitude >= rightMagnitude) {
      return Offset(dx, -SwipeDismissWrapper._flyAwayDistance);
    }
    if (leftMagnitude >= rightMagnitude) {
      return Offset(-SwipeDismissWrapper._flyAwayDistance, dy);
    }
    return Offset(SwipeDismissWrapper._flyAwayDistance, dy);
  }

  Future<void> _animateTo(Offset target, {VoidCallback? then}) async {
    _animationStart = _dragOffset;
    _animationEnd = target;
    _controller
      ..value = 0
      ..duration = Duration(milliseconds: target == Offset.zero ? 220 : 200);
    await _controller.forward();
    if (then != null) then();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.deferToChild,
      onPanStart: _onPanStart,
      onPanUpdate: _onPanUpdate,
      onPanEnd: _onPanEnd,
      child: Transform.translate(offset: _dragOffset, child: widget.child),
    );
  }
}
