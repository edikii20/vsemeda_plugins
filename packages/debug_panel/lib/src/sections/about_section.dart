import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AboutSection extends StatelessWidget {
  const AboutSection({super.key});

  String get _buildMode {
    if (kReleaseMode) return 'release';
    if (kProfileMode) return 'profile';
    return 'debug';
  }

  Map<String, String> _collect() {
    final host = DebugPanelGate.host;
    final info = host?.appInfo;
    final env = host?.environment;
    return {
      'Brand': info?.brand ?? 'unknown',
      'Env': DebugPanelGate.currentEnv,
      'Build mode': _buildMode,
      'App version': info?.appVersion == null
          ? '—'
          : '${info!.appVersion}+${info.buildNumber ?? '?'}',
      'Bundle': info?.bundleId ?? '—',
      'Host (current)': env?.currentHost ?? '—',
      'Host (default)': env?.defaultHost ?? '—',
      'Host overridden': (env?.isHostOverridden ?? false).toString(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final data = _collect();
    return DebugSection(
      title: 'О сборке',
      icon: Icons.info_outline,
      trailing: IconButton(
        tooltip: 'Скопировать всё',
        icon: const Icon(Icons.copy_all, color: Colors.white70, size: 18),
        onPressed: () async {
          final text = data.entries
              .map((e) => '${e.key}: ${e.value}')
              .join('\n');
          await Clipboard.setData(ClipboardData(text: text));
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Информация скопирована'),
              duration: Duration(milliseconds: 1200),
              behavior: SnackBarBehavior.floating,
              margin: EdgeInsets.all(12),
            ),
          );
        },
      ),
      children: withRowDividers(
        data.entries
            .map((e) => DebugTile(label: e.key, value: e.value))
            .toList(),
      ),
    );
  }
}
