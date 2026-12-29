import 'package:debug_panel/src/controller.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Карточка с быстрыми тумблерами отладки UI: замедление анимаций, подсветка
/// касаний, performance overlay и оверлей семантики.
class DebugToolsSection extends StatelessWidget {
  const DebugToolsSection({super.key});

  static const _scales = <double>[1, 2, 5, 10];

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<DebugPanelController>()) {
      return const SizedBox.shrink();
    }
    final ctrl = Get.find<DebugPanelController>();
    return DebugSection(
      title: 'Инструменты отладки',
      icon: Icons.tune,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Замедление анимаций',
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
              const SizedBox(height: 2),
              const Text(
                'Проиграть переходы покадрово',
                style: TextStyle(color: Colors.white54, fontSize: 11),
              ),
              const SizedBox(height: 8),
              Obx(
                () => Wrap(
                  spacing: 6,
                  children: _scales.map((s) {
                    final selected = ctrl.animationScale.value == s;
                    return ChoiceChip(
                      label: Text(s == 1 ? 'выкл' : '×${s.toInt()}'),
                      labelStyle: TextStyle(
                        color: selected ? Colors.black : Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                      selected: selected,
                      showCheckmark: false,
                      onSelected: (_) => ctrl.setAnimationScale(s),
                      selectedColor: const Color(0xffA48BFF),
                      backgroundColor: const Color(0xff1B1B1F),
                      side: const BorderSide(color: Color(0xff2D2D38)),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Obx(
          () => SwitchListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            secondary: const Icon(
              Icons.touch_app_outlined,
              color: Colors.white70,
              size: 20,
            ),
            title: const Text(
              'Подсветка касаний',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
            subtitle: const Text(
              'Круги под пальцами (демо/скринкасты)',
              style: TextStyle(color: Colors.white54, fontSize: 11),
            ),
            value: ctrl.showTouches.value,
            onChanged: (_) => ctrl.toggleTouches(),
          ),
        ),
        Obx(
          () => SwitchListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            secondary: const Icon(
              Icons.speed_outlined,
              color: Colors.white70,
              size: 20,
            ),
            title: const Text(
              'Performance overlay',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
            subtitle: const Text(
              'UI / raster бары от движка',
              style: TextStyle(color: Colors.white54, fontSize: 11),
            ),
            value: ctrl.showPerformanceOverlay.value,
            onChanged: (_) => ctrl.togglePerformanceOverlay(),
          ),
        ),
      ],
    );
  }
}
