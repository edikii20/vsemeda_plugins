import 'dart:math' as math;

import 'package:debug_panel/src/infrastructure/fps_monitor.dart';
import 'package:debug_panel/src/infrastructure/thermal_monitor.dart';
import 'package:debug_panel/src/widgets/metric_widgets.dart';
import 'package:flutter/material.dart';

const _levels = [metricSuccess, metricCaution, metricWarning, metricError];

Color thermalColor(ThermalLevel level) => switch (level) {
  ThermalLevel.normal => metricSuccess,
  ThermalLevel.elevated => metricCaution,
  ThermalLevel.high => metricWarning,
  ThermalLevel.critical => metricError,
  ThermalLevel.unknown => metricMuted,
};

Color cpuColor(double? percent) {
  if (percent == null) return metricMuted;
  if (percent < 25) return metricSuccess;
  if (percent < 60) return metricWarning;
  return metricError;
}

Color batteryTemperatureColor(double? celsius) {
  if (celsius == null) return metricMuted;
  if (celsius < 38) return metricSuccess;
  if (celsius < 42) return metricWarning;
  return metricError;
}

String formatCpu(double? percent) =>
    percent == null ? '—' : '${percent.toStringAsFixed(0)}%';

String formatTemperature(double? celsius) =>
    celsius == null ? '—' : '${celsius.toStringAsFixed(1)}°';

int _levelIndex(ThermalLevel level) => switch (level) {
  ThermalLevel.normal => 0,
  ThermalLevel.elevated => 1,
  ThermalLevel.high => 2,
  ThermalLevel.critical => 3,
  ThermalLevel.unknown => -1,
};

String _levelHint(ThermalLevel level) => switch (level) {
  ThermalLevel.normal => 'Без ограничений',
  ThermalLevel.elevated => 'Телефон тёплый, частоты не режутся',
  ThermalLevel.high => 'Система может снижать частоты',
  ThermalLevel.critical => 'Система режет производительность',
  ThermalLevel.unknown => 'Система не отдаёт уровень',
};

class ThermalPanel extends StatelessWidget {
  const ThermalPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final monitor = DebugThermal.instance;
    return StreamBuilder<ThermalSnapshot>(
      stream: monitor.stream,
      initialData: monitor.current,
      builder: (context, snapshot) {
        final snap = snapshot.data ?? monitor.current;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          child: snap.isSupported
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _LevelCard(snap: snap),
                    const SizedBox(height: 10),
                    _CpuCard(snap: snap),
                    const SizedBox(height: 10),
                    _InfoChips(snap: snap),
                    if (snap.headroom != null) ...[
                      const SizedBox(height: 10),
                      _HeadroomBar(headroom: snap.headroom!),
                    ],
                    const SizedBox(height: 16),
                    const _ChangesTimeline(),
                    const SizedBox(height: 14),
                    const MetricNote(
                      text:
                          'Открытая панель сама нагружает CPU. Для честного '
                          'замера закройте её и смотрите на FAB.',
                    ),
                    if (FpsSnapshot.isDebugBuild) ...[
                      const SizedBox(height: 6),
                      const MetricNote(
                        icon: Icons.warning_amber_rounded,
                        color: metricWarning,
                        text:
                            'Debug-сборка: CPU завышен в разы. Сравнивать '
                            'сборки — только в profile или release.',
                      ),
                    ],
                    if (snap.batteryTemperature == null) ...[
                      const SizedBox(height: 6),
                      const MetricNote(
                        text:
                            'iOS не отдаёт температуру в градусах — только '
                            'уровень нагрева системы.',
                      ),
                    ],
                  ],
                )
              : const _Unsupported(),
        );
      },
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.snap});

  final ThermalSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final color = thermalColor(snap.level);
    return MetricCard(
      tint: color,
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: _levelIndex(snap.level) + 1.0),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, progress, _) => SizedBox(
              width: 104,
              height: 60,
              child: CustomPaint(
                painter: _GaugePainter(progress: progress),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Icon(Icons.thermostat_rounded, color: color, size: 24),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const MetricCaption('Нагрев системы'),
                const SizedBox(height: 4),
                Text(
                  snap.levelLabel,
                  style: TextStyle(
                    fontSize: 24,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _levelHint(snap.level),
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
                if (snap.state != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      snap.state!,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white54,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter({required this.progress});

  final double progress;

  static const _gap = 0.07;
  static const _stroke = 9.0;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width / 2, size.height) - _stroke / 2;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height),
      radius: radius,
    );
    final segment = math.pi / _levels.length;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < _levels.length; i++) {
      final start = math.pi + i * segment + _gap / 2;
      final sweep = segment - _gap;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        paint..color = _levels[i].withValues(alpha: 0.14),
      );
      final fill = (progress - i).clamp(0.0, 1.0);
      if (fill > 0) {
        canvas.drawArc(
          rect,
          start,
          sweep * fill,
          false,
          paint..color = _levels[i],
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.progress != progress;
}

class _CpuCard extends StatelessWidget {
  const _CpuCard({required this.snap});

  final ThermalSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final samples = snap.cpuHistory;
    final color = cpuColor(snap.cpuPercent);
    final average = samples.isEmpty
        ? null
        : samples.reduce((a, b) => a + b) / samples.length;
    final peak = samples.isEmpty ? null : samples.reduce(math.max);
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
                  const MetricCaption('CPU приложения'),
                  const SizedBox(height: 4),
                  Text(
                    formatCpu(snap.cpuPercent),
                    style: TextStyle(
                      fontSize: 28,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      color: color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const Spacer(),
              MetricMiniStat(label: 'среднее', value: formatCpu(average)),
              const SizedBox(width: 14),
              MetricMiniStat(label: 'пик', value: formatCpu(peak)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 64,
            child: samples.length < 2
                ? const Center(
                    child: Text(
                      'Собираю замеры…',
                      style: TextStyle(fontSize: 11, color: Colors.white38),
                    ),
                  )
                : CustomPaint(
                    size: Size.infinite,
                    painter: _CpuChartPainter(samples: samples, color: color),
                  ),
          ),
          const SizedBox(height: 6),
          const Row(
            children: [
              Text(
                '2 мин',
                style: TextStyle(fontSize: 9, color: Colors.white38),
              ),
              Spacer(),
              Text(
                '100% = одно ядро',
                style: TextStyle(fontSize: 9, color: Colors.white38),
              ),
              Spacer(),
              Text(
                'сейчас',
                style: TextStyle(fontSize: 9, color: Colors.white38),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CpuChartPainter extends CustomPainter {
  const _CpuChartPainter({required this.samples, required this.color});

  final List<double> samples;
  final Color color;

  static const _slots = 60;
  static const _guide = 25.0;

  @override
  void paint(Canvas canvas, Size size) {
    final peak = samples.reduce(math.max);
    final maxY = math.max(peak * 1.25, 30.0);
    double yOf(double v) => size.height * (1 - (v / maxY).clamp(0.0, 1.0));
    final step = size.width / (_slots - 1);
    final startX = size.width - (samples.length - 1) * step;

    final guideY = yOf(_guide);
    final dash = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..strokeWidth = 0.6;
    for (var x = 0.0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, guideY), Offset(x + 3, guideY), dash);
    }
    final label = TextPainter(
      text: const TextSpan(
        text: '25%',
        style: TextStyle(fontSize: 8, color: Colors.white38),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, Offset(0, guideY - label.height - 1));

    final points = [
      for (var i = 0; i < samples.length; i++)
        Offset(startX + i * step, yOf(samples[i])),
    ];
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final cur = points[i];
      final midX = (prev.dx + cur.dx) / 2;
      line.cubicTo(midX, prev.dy, midX, cur.dy, cur.dx, cur.dy);
    }
    final area = Path.from(line)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas
      ..drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      )
      ..drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      )
      ..drawCircle(
        points.last,
        6,
        Paint()..color = color.withValues(alpha: 0.25),
      )
      ..drawCircle(points.last, 3.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_CpuChartPainter old) =>
      old.samples != samples || old.color != color;
}

class _InfoChips extends StatelessWidget {
  const _InfoChips({required this.snap});

  final ThermalSnapshot snap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (snap.batteryTemperature != null)
          MetricChip(
            icon: Icons.device_thermostat,
            label: 'Батарея',
            value: formatTemperature(snap.batteryTemperature),
            color: batteryTemperatureColor(snap.batteryTemperature),
          ),
        MetricChip(
          icon: Icons.battery_std_rounded,
          label: 'Заряд',
          value: snap.batteryLevel == null ? '—' : '${snap.batteryLevel}%',
        ),
        MetricChip(
          icon: Icons.bolt_rounded,
          label: 'Зарядка',
          value: switch (snap.charging) {
            true => 'идёт',
            false => 'нет',
            null => '—',
          },
          color: snap.charging ?? false ? metricCaution : null,
        ),
        MetricChip(
          icon: Icons.eco_outlined,
          label: 'Энергосбережение',
          value: switch (snap.lowPowerMode) {
            true => 'вкл',
            false => 'выкл',
            null => '—',
          },
          color: snap.lowPowerMode ?? false ? metricCaution : null,
        ),
        if (snap.cores != null)
          MetricChip(
            icon: Icons.memory_rounded,
            label: 'Ядер',
            value: '${snap.cores}',
          ),
      ],
    );
  }
}

class _HeadroomBar extends StatelessWidget {
  const _HeadroomBar({required this.headroom});

  final double headroom;

  @override
  Widget build(BuildContext context) {
    final color = headroom < 0.6
        ? metricSuccess
        : headroom < 0.85
        ? metricWarning
        : metricError;
    return MetricCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MetricCaption('Запас до троттлинга'),
              const Spacer(),
              Text(
                headroom.toStringAsFixed(2),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: headroom.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: Colors.white10,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '1.0 — система начнёт снижать частоты',
            style: TextStyle(fontSize: 9, color: Colors.white38),
          ),
        ],
      ),
    );
  }
}

class _ChangesTimeline extends StatelessWidget {
  const _ChangesTimeline();

  String _time(DateTime t) => [
    t.hour,
    t.minute,
    t.second,
  ].map((v) => v.toString().padLeft(2, '0')).join(':');

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<ThermalChange>>(
      valueListenable: DebugThermal.instance.changes,
      builder: (context, changes, _) {
        final items = changes.reversed.toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const MetricCaption('Смена уровня за сессию'),
            const SizedBox(height: 8),
            if (items.isEmpty)
              const Row(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 14,
                    color: metricSuccess,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Уровень не менялся',
                    style: TextStyle(fontSize: 11, color: Colors.white54),
                  ),
                ],
              )
            else
              for (var i = 0; i < items.length; i++)
                _TimelineRow(
                  change: items[i],
                  time: _time(items[i].time),
                  isLast: i == items.length - 1,
                ),
          ],
        );
      },
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.change,
    required this.time,
    required this.isLast,
  });

  final ThermalChange change;
  final String time;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final color = thermalColor(change.level);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 14,
            child: Column(
              children: [
                const SizedBox(height: 3),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.5),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: metricOutline,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '${change.from} → ',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white54,
                        ),
                      ),
                      Text(
                        change.to,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        time,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white38,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      change.route ?? 'экран неизвестен',
                      if (change.cpuPercent != null)
                        'CPU ${formatCpu(change.cpuPercent)}',
                      if (change.batteryTemperature != null)
                        formatTemperature(change.batteryTemperature),
                    ].join(' · '),
                    style: const TextStyle(fontSize: 10, color: Colors.white38),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Unsupported extends StatelessWidget {
  const _Unsupported();

  @override
  Widget build(BuildContext context) {
    return const MetricCard(
      tint: Colors.orangeAccent,
      child: Row(
        children: [
          Icon(Icons.build_circle_outlined, color: Colors.orangeAccent),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Нативная часть не подключена — пересоберите приложение.',
              style: TextStyle(color: Colors.orangeAccent, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}
