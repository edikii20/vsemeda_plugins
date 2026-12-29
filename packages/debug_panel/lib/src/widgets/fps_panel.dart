import 'dart:math' as math;

import 'package:debug_panel/src/infrastructure/fps_monitor.dart';
import 'package:debug_panel/src/widgets/metric_widgets.dart';
import 'package:flutter/material.dart';

const _uiColor = Color(0xffA48BFF);
const _rasterColor = Color(0xff60A5FA);

Color fpsColor(FpsSnapshot snap) {
  final fps = snap.fps;
  if (fps == null) return metricMuted;
  final ratio = fps / snap.refreshRate;
  if (ratio >= 0.9) return metricSuccess;
  if (ratio >= 0.5) return metricWarning;
  return metricError;
}

String formatMs(double? ms) => ms == null ? '—' : '${ms.toStringAsFixed(1)} мс';

class FpsPanel extends StatelessWidget {
  const FpsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final monitor = DebugFps.instance;
    return StreamBuilder<FpsSnapshot>(
      stream: monitor.stream,
      initialData: monitor.current,
      builder: (context, snapshot) {
        final snap = snapshot.data ?? monitor.current;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FpsCard(snap: snap),
              const SizedBox(height: 10),
              _FrameTimeCard(snap: snap),
              const SizedBox(height: 10),
              _FrameChips(snap: snap),
              const SizedBox(height: 14),
              const MetricNote(
                text:
                    'Считаются только кадры, которые движок реально '
                    'отрисовал. Когда экран стоит, кадров нет — это не лаг.',
              ),
              if (FpsSnapshot.isDebugBuild) ...[
                const SizedBox(height: 6),
                const MetricNote(
                  icon: Icons.warning_amber_rounded,
                  color: metricWarning,
                  text:
                      'Debug-сборка: время кадра в разы хуже, чем в '
                      'release. Плавность проверять в profile.',
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _FpsCard extends StatelessWidget {
  const _FpsCard({required this.snap});

  final FpsSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final color = fpsColor(snap);
    final fps = snap.fps;
    return MetricCard(
      tint: fps == null ? null : color,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const MetricCaption('Кадров в секунду'),
                const SizedBox(height: 6),
                MetricValue(
                  fps == null ? 'простой' : fps.toStringAsFixed(0),
                  color: color,
                ),
                const SizedBox(height: 6),
                Text(
                  fps == null
                      ? 'Экран не перерисовывается'
                      : 'из ${snap.refreshRate.round()} Гц экрана',
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 64,
            height: 64,
            child: CustomPaint(
              painter: _RingPainter(
                value: fps == null
                    ? 0
                    : (fps.roundToDouble() / snap.refreshRate).clamp(0.0, 1.0),
                color: color,
              ),
              child: Center(
                child: Icon(Icons.speed_rounded, color: color, size: 22),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 7.0;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 - stroke / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      paint..color = color.withValues(alpha: 0.14),
    );
    if (value > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color;
}

class _FrameTimeCard extends StatelessWidget {
  const _FrameTimeCard({required this.snap});

  final FpsSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final worst = snap.worstFrameMs;
    return MetricCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const MetricCaption('Время кадра'),
                  const SizedBox(height: 4),
                  MetricValue(
                    formatMs(worst),
                    color: worst == null
                        ? metricMuted
                        : worst > snap.budgetMs
                        ? metricError
                        : metricSuccess,
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'худший из последних',
                    style: TextStyle(fontSize: 9, color: Colors.white38),
                  ),
                ],
              ),
              const Spacer(),
              MetricMiniStat(
                label: 'UI, ср.',
                value: formatMs(snap.avgBuildMs),
              ),
              const SizedBox(width: 14),
              MetricMiniStat(
                label: 'Raster, ср.',
                value: formatMs(snap.avgRasterMs),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 72,
            child: snap.frames.isEmpty
                ? const Center(
                    child: Text(
                      'Кадров пока не было',
                      style: TextStyle(fontSize: 11, color: Colors.white38),
                    ),
                  )
                : CustomPaint(
                    size: Size.infinite,
                    painter: _FrameChartPainter(
                      frames: snap.frames,
                      budgetMs: snap.budgetMs,
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const _Legend(color: _uiColor, label: 'UI'),
              const SizedBox(width: 12),
              const _Legend(color: _rasterColor, label: 'Raster'),
              const SizedBox(width: 12),
              const _Legend(color: metricError, label: 'дольше бюджета'),
              const Spacer(),
              Text(
                '${snap.frames.length} кадров',
                style: const TextStyle(fontSize: 9, color: Colors.white38),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 9, color: Colors.white54)),
      ],
    );
  }
}

class _FrameChartPainter extends CustomPainter {
  const _FrameChartPainter({required this.frames, required this.budgetMs});

  final List<FrameCost> frames;
  final double budgetMs;

  static const _slots = 60;

  @override
  void paint(Canvas canvas, Size size) {
    final worst = frames.map((f) => f.worstMs).reduce(math.max);
    final maxY = math.max(worst * 1.15, budgetMs * 2);
    double heightOf(double ms) =>
        (size.height * (ms / maxY)).clamp(1.0, size.height);

    final budgetY = size.height - heightOf(budgetMs);
    final dash = Paint()
      ..color = metricWarning.withValues(alpha: 0.6)
      ..strokeWidth = 0.6;
    for (var x = 0.0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, budgetY), Offset(x + 3, budgetY), dash);
    }
    final label = TextPainter(
      text: TextSpan(
        text: 'бюджет ${budgetMs.toStringAsFixed(1)} мс',
        style: const TextStyle(fontSize: 8, color: metricWarning),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, Offset(0, budgetY - label.height - 1));

    final slot = size.width / _slots;
    final barWidth = math.max((slot - 2) / 2, 1.0);
    final offset = _slots - frames.length;
    for (var i = 0; i < frames.length; i++) {
      final frame = frames[i];
      final x = (offset + i) * slot;
      _bar(
        canvas,
        size,
        x,
        barWidth,
        heightOf(frame.buildMs),
        frame.buildMs > budgetMs ? metricError : _uiColor,
      );
      _bar(
        canvas,
        size,
        x + barWidth,
        barWidth,
        heightOf(frame.rasterMs),
        frame.rasterMs > budgetMs ? metricError : _rasterColor,
      );
    }
  }

  void _bar(
    Canvas canvas,
    Size size,
    double x,
    double width,
    double height,
    Color color,
  ) {
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(x, size.height - height, width, height),
        topLeft: const Radius.circular(1.5),
        topRight: const Radius.circular(1.5),
      ),
      Paint()..color = color.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(_FrameChartPainter old) =>
      old.frames != frames || old.budgetMs != budgetMs;
}

class _FrameChips extends StatelessWidget {
  const _FrameChips({required this.snap});

  final FpsSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final janky = snap.jankyFrameCount;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        MetricChip(
          icon: janky > 0
              ? Icons.warning_amber_rounded
              : Icons.check_circle_outline,
          label: 'Лагов',
          value: '$janky из ${snap.frames.length}',
          color: snap.frames.isEmpty
              ? null
              : janky > 0
              ? metricError
              : metricSuccess,
        ),
        MetricChip(
          icon: Icons.timer_outlined,
          label: 'Бюджет',
          value: formatMs(snap.budgetMs),
        ),
        MetricChip(
          icon: Icons.monitor_heart_outlined,
          label: 'Экран',
          value: '${snap.refreshRate.round()} Гц',
        ),
      ],
    );
  }
}
