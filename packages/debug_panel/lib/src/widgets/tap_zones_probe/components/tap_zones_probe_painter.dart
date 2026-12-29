part of '../tap_zones_probe.dart';

class _TapZonesProbePainter extends CustomPainter {
  _TapZonesProbePainter(this.marks);

  final List<({Offset position, bool handled})> marks;

  @override
  void paint(Canvas canvas, Size size) {
    for (final mark in marks) {
      final color = mark.handled
          ? const Color(0xFF17925A)
          : const Color(0xFFD23F3F);
      canvas
        ..drawCircle(
          mark.position,
          22,
          Paint()..color = color.withValues(alpha: 0.18),
        )
        ..drawCircle(
          mark.position,
          22,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        )
        ..drawCircle(mark.position, 3, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_TapZonesProbePainter old) => old.marks != marks;
}
