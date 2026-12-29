import 'package:flutter/material.dart';

const metricSuccess = Color(0xff34D399);
const metricCaution = Color(0xffFACC15);
const metricWarning = Color(0xffFB923C);
const metricError = Color(0xffF87171);
const metricMuted = Colors.white54;
const metricSurface = Color(0x0AFFFFFF);
const metricOutline = Color(0xff2D2D38);

class MetricCard extends StatelessWidget {
  const MetricCard({required this.child, super.key, this.tint});

  final Widget child;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final tint = this.tint;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: tint?.withValues(alpha: 0.28) ?? metricOutline,
          width: 0.6,
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tint?.withValues(alpha: 0.16) ?? metricSurface,
            tint?.withValues(alpha: 0.03) ?? metricSurface,
          ],
        ),
      ),
      child: child,
    );
  }
}

class MetricCaption extends StatelessWidget {
  const MetricCaption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 9,
        color: Colors.white60,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    );
  }
}

class MetricValue extends StatelessWidget {
  const MetricValue(this.text, {required this.color, super.key});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 28,
        height: 1,
        fontWeight: FontWeight.w800,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

class MetricMiniStat extends StatelessWidget {
  const MetricMiniStat({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 9, color: Colors.white38)),
      ],
    );
  }
}

class MetricChip extends StatelessWidget {
  const MetricChip({
    required this.icon,
    required this.label,
    required this.value,
    super.key,
    this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
      decoration: BoxDecoration(
        color: color?.withValues(alpha: 0.1) ?? metricSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color?.withValues(alpha: 0.3) ?? metricOutline,
          width: 0.6,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color ?? Colors.white70),
          const SizedBox(width: 5),
          Text(
            '$label ',
            style: const TextStyle(fontSize: 11, color: Colors.white54),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color ?? Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class MetricNote extends StatelessWidget {
  const MetricNote({
    required this.text,
    super.key,
    this.icon = Icons.info_outline_rounded,
    this.color = Colors.white38,
  });

  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 12, color: color),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 10, height: 1.35, color: color),
          ),
        ),
      ],
    );
  }
}
