import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:flutter/material.dart';

Color inspectorToneColor(DebugInspectorTone tone) => switch (tone) {
  DebugInspectorTone.neutral => const Color(0xff9CA3AF),
  DebugInspectorTone.green => const Color(0xff34D399),
  DebugInspectorTone.red => const Color(0xffF87171),
  DebugInspectorTone.blue => const Color(0xff60A5FA),
  DebugInspectorTone.purple => const Color(0xffA48BFF),
  DebugInspectorTone.orange => const Color(0xffFB923C),
};

class InspectorChipWrap extends StatelessWidget {
  final List<DebugInspectorChip> chips;

  const InspectorChipWrap({required this.chips, super.key});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [for (final chip in chips) InspectorChip(chip: chip)],
    );
  }
}

class InspectorChip extends StatelessWidget {
  final DebugInspectorChip chip;

  const InspectorChip({required this.chip, super.key});

  @override
  Widget build(BuildContext context) {
    final color = inspectorToneColor(chip.tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: chip.selected ? 0.26 : 0.12),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: color.withValues(alpha: chip.selected ? 0.7 : 0.18),
        ),
      ),
      child: Text(
        chip.label,
        style: TextStyle(
          color: chip.tone == DebugInspectorTone.neutral
              ? Colors.white70
              : color,
          fontSize: 11.5,
          fontWeight: chip.selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}
