import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:debug_panel/src/sections/overrides_page.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:flutter/material.dart';

/// Карточка-вход в экран оверрайдов одного источника (Remote Config /
/// App Settings). Показывает счётчик ключей/оверрайдов и открывает
/// [OverridesPage].
class OverridesSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final DebugOverridesController controller;
  final String routeName;

  const OverridesSection({
    required this.title,
    required this.controller,
    required this.routeName,
    super.key,
    this.icon = Icons.tune,
  });

  @override
  Widget build(BuildContext context) {
    final entries = controller.entries;
    final overrideCount = entries.where((e) => e.isOverridden).length;
    final viewOnly = !controller.supportsOverrides;

    return DebugSection(
      title:
          '$title (${entries.length}${overrideCount > 0 ? ', overrides: $overrideCount' : ''})',
      icon: icon,
      children: [
        if (viewOnly)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Оверрайды не подключены — только просмотр.',
              style: TextStyle(color: Colors.orangeAccent, fontSize: 11),
            ),
          ),
        DebugActionTile(
          label: 'Открыть',
          subtitle:
              '${entries.length} ключей · ${overrideCount > 0 ? "$overrideCount с оверрайдом" : "оверрайдов нет"}',
          icon: Icons.arrow_forward,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  OverridesPage(title: title, controller: controller),
              settings: RouteSettings(name: routeName),
            ),
          ),
        ),
      ],
    );
  }
}
