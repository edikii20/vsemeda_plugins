import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:flutter/material.dart';

/// Тумблеры отправки событий по сервисам аналитики.
class AnalyticsSendingSection extends StatefulWidget {
  final DebugTogglesController controller;

  const AnalyticsSendingSection({required this.controller, super.key});

  @override
  State<AnalyticsSendingSection> createState() =>
      _AnalyticsSendingSectionState();
}

class _AnalyticsSendingSectionState extends State<AnalyticsSendingSection> {
  Future<void> _toggle(DebugToggleEntry entry, bool value) async {
    await widget.controller.setValue(entry.key, value: value);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.controller.entries;
    final enabledCount = entries.where((e) => e.value).length;

    return DebugSection(
      title: 'Отправка в сервисы ($enabledCount/${entries.length})',
      icon: Icons.send_outlined,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(14, 10, 14, 4),
          child: Text(
            'Выключенный сервис не получает событий. Если его SDK уже '
            'запущен, собственные автособытия SDK прекратятся после '
            'перезапуска приложения.',
            style: TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ),
        for (final entry in entries)
          SwitchListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            title: Text(
              entry.label,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
            subtitle: Text(
              entry.value == entry.defaultValue
                  ? 'по умолчанию'
                  : 'изменено (по умолчанию ${entry.defaultValue ? 'вкл' : 'выкл'})',
              style: TextStyle(
                color: entry.value == entry.defaultValue
                    ? Colors.white54
                    : Colors.orangeAccent,
                fontSize: 11,
              ),
            ),
            value: entry.value,
            onChanged: (value) => _toggle(entry, value),
          ),
      ],
    );
  }
}
