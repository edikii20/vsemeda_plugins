import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:flutter/material.dart';

/// Сброс онбординга / first-run флагов через [DebugPanelHost.resetOnboarding].
class OnboardingSection extends StatelessWidget {
  const OnboardingSection({super.key});

  Future<void> _reset(BuildContext context) async {
    final reset = DebugPanelGate.host?.resetOnboarding;
    if (reset == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xff1B1B1F),
        title: const Text(
          'Сбросить онбординг?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Онбординг и обучающие подсказки (showcase) покажутся заново '
          'при следующем запуске соответствующих экранов.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Сбросить',
              style: TextStyle(color: Color(0xffA48BFF)),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await reset();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Онбординг сброшен'),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.all(12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (DebugPanelGate.host?.resetOnboarding == null) {
      return const SizedBox.shrink();
    }
    return DebugSection(
      title: 'Онбординг',
      icon: Icons.flag_outlined,
      children: [
        DebugActionTile(
          label: 'Сбросить онбординг',
          subtitle: 'Показать онбординг и showcase заново',
          icon: Icons.restart_alt,
          color: const Color(0xffA48BFF),
          onTap: () => _reset(context),
        ),
      ],
    );
  }
}
