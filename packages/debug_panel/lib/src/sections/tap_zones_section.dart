import 'package:debug_panel/src/controller.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class TapZonesSection extends StatelessWidget {
  const TapZonesSection({super.key});

  static String _two(int v) => v.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<DebugPanelController>()) {
      return const SizedBox.shrink();
    }
    final ctrl = Get.find<DebugPanelController>();
    return Obx(
      () => DebugSection(
        title: 'Зоны нажатия',
        icon: Icons.ads_click,
        trailing: ctrl.tapMisses.isEmpty
            ? null
            : IconButton(
                icon: const Icon(
                  Icons.delete_outline,
                  color: Colors.white70,
                  size: 18,
                ),
                onPressed: ctrl.clearTapMisses,
              ),
        children: [
          SwitchListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            secondary: const Icon(
              Icons.ads_click,
              color: Colors.white70,
              size: 20,
            ),
            title: const Text(
              'Проверка зон нажатия',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
            subtitle: const Text(
              'Зелёный круг — тап дошёл до кнопки, красный — под пальцем '
              'нет обработчика. Промахи и серии из 3+ тапов в одну точку '
              'попадают в журнал',
              style: TextStyle(color: Colors.white54, fontSize: 11),
            ),
            value: ctrl.showTapZones,
            onChanged: (_) => ctrl.toggleTapZones(),
          ),
          if (ctrl.tapMisses.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: Text(
                'Промахов пока нет',
                style: TextStyle(color: Colors.white54, fontSize: 11),
              ),
            ),
          for (final miss in ctrl.tapMisses)
            DebugTile(
              label: miss.isSeries
                  ? 'Серия из ${miss.count} тапов'
                  : 'Тап мимо кнопки',
              value:
                  '${miss.route} · '
                  'x ${miss.position.dx.round()}, '
                  'y ${miss.position.dy.round()} · '
                  '${_two(miss.time.hour)}:${_two(miss.time.minute)}:'
                  '${_two(miss.time.second)}',
            ),
        ],
      ),
    );
  }
}
