import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';

class ShowcasesSection extends StatefulWidget {
  const ShowcasesSection({super.key});

  @override
  State<ShowcasesSection> createState() => _ShowcasesSectionState();
}

class _ShowcasesSectionState extends State<ShowcasesSection> {
  final _box = GetStorage();

  List<DebugShowcaseKey> get _keys =>
      DebugPanelGate.host?.showcases ?? const <DebugShowcaseKey>[];

  bool _seen(DebugShowcaseKey k) => _box.read<bool>(k.storageKey) ?? false;

  Future<void> _toggle(DebugShowcaseKey k) async {
    if (_seen(k)) {
      await _box.remove(k.storageKey);
    } else {
      await _box.write(k.storageKey, true);
    }
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _resetAll() async {
    for (final k in _keys) {
      await _box.remove(k.storageKey);
    }
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Все showcase сброшены'),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.all(12),
      ),
    );
  }

  Future<void> _markAllSeen() async {
    for (final k in _keys) {
      await _box.write(k.storageKey, true);
    }
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final keys = _keys;
    final seenCount = keys.where(_seen).length;

    return DebugSection(
      title: 'Showcases ($seenCount/${keys.length} seen)',
      icon: Icons.school_outlined,
      children: [
        ...keys.map((k) {
          final seen = _seen(k);
          return SwitchListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            title: Text(
              k.label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontFamily: 'monospace',
              ),
            ),
            subtitle: Text(
              seen ? 'seen' : 'not seen',
              style: TextStyle(
                color: seen ? Colors.greenAccent : Colors.white54,
                fontSize: 11,
              ),
            ),
            value: seen,
            onChanged: (_) => _toggle(k),
          );
        }),
        const Divider(height: 1),
        DebugActionTile(
          label: 'Mark all as seen',
          icon: Icons.done_all,
          onTap: _markAllSeen,
        ),
        DebugActionTile(
          label: 'Reset all',
          icon: Icons.refresh,
          color: Colors.orangeAccent,
          onTap: _resetAll,
        ),
      ],
    );
  }
}
