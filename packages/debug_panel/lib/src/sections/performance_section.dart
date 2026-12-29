import 'dart:io';

import 'package:debug_panel/src/controller.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:debug_panel/src/widgets/fps_panel.dart';
import 'package:debug_panel/src/widgets/thermal_panel.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class PerformanceSection extends StatefulWidget {
  const PerformanceSection({super.key});

  @override
  State<PerformanceSection> createState() => _PerformanceSectionState();
}

class _PerformanceSectionState extends State<PerformanceSection> {
  String get _rss {
    try {
      final bytes = ProcessInfo.currentRss;
      return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
    } on Object catch (_) {
      return 'N/A';
    }
  }

  String get _maxRss {
    try {
      final bytes = ProcessInfo.maxRss;
      return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
    } on Object catch (_) {
      return 'N/A';
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.isRegistered<DebugPanelController>()
        ? Get.find<DebugPanelController>()
        : null;

    return Column(
      children: [
        // ── FPS / frame-time live panel ──────────────────────────
        DebugSection(
          title: 'FPS',
          icon: Icons.show_chart,
          trailing: ctrl == null
              ? null
              : _FabSwitch(
                  value: ctrl.showFpsInFab,
                  onChanged: ctrl.toggleFpsInFab,
                ),
          children: const [FpsPanel()],
        ),
        DebugSection(
          title: 'Нагрев и CPU',
          icon: Icons.thermostat_outlined,
          trailing: ctrl == null
              ? null
              : _FabSwitch(
                  value: ctrl.showThermalInFab,
                  onChanged: ctrl.toggleThermalInFab,
                ),
          children: const [ThermalPanel()],
        ),
        // ── Memory (RSS) ─────────────────────────────────────────
        DebugSection(
          title: 'Память',
          icon: Icons.memory,
          trailing: IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70, size: 18),
            onPressed: () => setState(() {}),
          ),
          children: [
            DebugTile(label: 'RSS (сейчас)', value: _rss),
            DebugTile(label: 'RSS (максимум с запуска)', value: _maxRss),
          ],
        ),
      ],
    );
  }
}

class _FabSwitch extends StatelessWidget {
  const _FabSwitch({required this.value, required this.onChanged});

  final RxBool value;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'в FAB-кнопке',
            style: TextStyle(
              color: value.value ? Colors.white : Colors.white54,
              fontSize: 10,
            ),
          ),
          Transform.scale(
            scale: 0.75,
            child: Switch(value: value.value, onChanged: (_) => onChanged()),
          ),
        ],
      ),
    );
  }
}
