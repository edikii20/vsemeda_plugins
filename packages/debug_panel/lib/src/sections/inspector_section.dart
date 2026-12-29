import 'package:debug_panel/src/controller.dart';
import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:debug_panel/src/widgets/inspector_chip.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

const _cardColor = Color(0xff1B1B22);
const _borderColor = Color(0xff2D2D38);

class InspectorSection extends StatefulWidget {
  final DebugInspector inspector;

  const InspectorSection({required this.inspector, super.key});

  @override
  State<InspectorSection> createState() => _InspectorSectionState();
}

class _InspectorSectionState extends State<InspectorSection> {
  late List<DebugInspectorBlock> _blocks;
  late DateTime _takenAt;

  @override
  void initState() {
    super.initState();
    _takeSnapshot();
  }

  void _takeSnapshot() {
    _takenAt = DateTime.now();
    try {
      _blocks = widget.inspector.snapshot();
    } on Object catch (e) {
      _blocks = [
        DebugInspectorBlock(
          title: 'Ошибка снимка',
          tone: DebugInspectorTone.red,
          rows: [DebugInspectorRow('error', value: '$e')],
        ),
      ];
    }
  }

  String get _takenAtText {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(_takenAt.hour)}:${two(_takenAt.minute)}:'
        '${two(_takenAt.second)}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.inspector.events != null &&
            Get.isRegistered<DebugPanelController>())
          _RealtimeToggleCard(
            title: widget.inspector.title,
            controller: Get.find<DebugPanelController>(),
          ),
        if (widget.inspector.actions.isNotEmpty)
          _ActionsCard(
            actions: widget.inspector.actions,
            onDone: () => setState(_takeSnapshot),
          ),
        _SnapshotBar(
          takenAt: _takenAtText,
          onRefresh: () => setState(_takeSnapshot),
        ),
        if (_blocks.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Пусто', style: TextStyle(color: Colors.white54)),
          ),
        for (final block in _blocks) _InspectorBlockCard(block: block),
      ],
    );
  }
}

class _ActionsCard extends StatelessWidget {
  final List<DebugInspectorAction> actions;
  final VoidCallback onDone;

  const _ActionsCard({required this.actions, required this.onDone});

  Future<void> _run(DebugInspectorAction action) async {
    await action.onTap();
    onDone();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 2),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (final action in actions)
              if (action.value case final value?)
                SwitchListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  title: Text(
                    action.label,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  subtitle: action.subtitle == null
                      ? null
                      : Text(
                          action.subtitle!,
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 11,
                          ),
                        ),
                  value: value,
                  onChanged: (_) => _run(action),
                )
              else
                ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  title: Text(
                    action.label,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  subtitle: action.subtitle == null
                      ? null
                      : Text(
                          action.subtitle!,
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 11,
                          ),
                        ),
                  trailing: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white70,
                    size: 20,
                  ),
                  onTap: () => _run(action),
                ),
          ],
        ),
      ),
    );
  }
}

class _SnapshotBar extends StatelessWidget {
  final String takenAt;
  final VoidCallback onRefresh;

  const _SnapshotBar({required this.takenAt, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
      child: Row(
        children: [
          const Icon(Icons.schedule, size: 13, color: Colors.white38),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Снимок на $takenAt',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ),
          Material(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              onTap: onRefresh,
              borderRadius: BorderRadius.circular(8),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.refresh, size: 14, color: Colors.white70),
                    SizedBox(width: 4),
                    Text(
                      'Обновить',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RealtimeToggleCard extends StatelessWidget {
  final String title;
  final DebugPanelController controller;

  const _RealtimeToggleCard({required this.title, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 2),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Obx(
          () => SwitchListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            secondary: const Icon(
              Icons.notifications_active_outlined,
              color: Colors.white70,
              size: 20,
            ),
            title: const Text(
              'Realtime-тосты',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
            subtitle: const Text(
              'Показывать изменения пушами поверх приложения',
              style: TextStyle(color: Colors.white54, fontSize: 11),
            ),
            value: controller.realtimeInspectors.contains(title),
            onChanged: (_) => controller.toggleRealtimeInspector(title),
          ),
        ),
      ),
    );
  }
}

class _InspectorBlockCard extends StatelessWidget {
  final DebugInspectorBlock block;

  const _InspectorBlockCard({required this.block});

  @override
  Widget build(BuildContext context) {
    final subtitle = block.subtitle;
    final trailing = block.trailing;
    final stripe = block.tone == DebugInspectorTone.neutral
        ? _borderColor
        : inspectorToneColor(block.tone);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3, color: stripe),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            block.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              height: 1.25,
                            ),
                          ),
                        ),
                        if (trailing != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            trailing,
                            style: TextStyle(
                              color: block.tone == DebugInspectorTone.neutral
                                  ? Colors.white38
                                  : inspectorToneColor(block.tone),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11.5,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                    if (block.chips.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      InspectorChipWrap(chips: block.chips),
                    ],
                    if (block.rows.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      for (final row in block.rows) _InspectorRow(row: row),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InspectorRow extends StatelessWidget {
  final DebugInspectorRow row;

  const _InspectorRow({required this.row});

  @override
  Widget build(BuildContext context) {
    final value = row.value;
    final label = row.label;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null)
            SizedBox(
              width: 84,
              child: Padding(
                padding: EdgeInsets.only(top: row.chips.isNotEmpty ? 4 : 1),
                child: Text(
                  label,
                  style: const TextStyle(color: Colors.white38, fontSize: 11.5),
                ),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (row.chips.isNotEmpty) InspectorChipWrap(chips: row.chips),
                if (value != null) ...[
                  if (row.chips.isNotEmpty) const SizedBox(height: 4),
                  SelectableText(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontFamily: 'monospace',
                      height: 1.3,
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
