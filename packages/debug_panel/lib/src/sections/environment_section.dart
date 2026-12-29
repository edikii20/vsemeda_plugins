import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:flutter/material.dart';

class EnvironmentSection extends StatefulWidget {
  const EnvironmentSection({super.key});

  @override
  State<EnvironmentSection> createState() => _EnvironmentSectionState();
}

class _EnvironmentSectionState extends State<EnvironmentSection> {
  final _customCtrl = TextEditingController();

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  DebugEnvironmentController? get _env => DebugPanelGate.host?.environment;

  void _apply(String url, {String? label}) {
    final env = _env;
    if (env == null) return;
    env.changeHost(url);
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('HOST → ${label ?? url}\nПерезайдите для чистого state'),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(12),
      ),
    );
  }

  void _reset() {
    _env?.resetHost();
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('HOST сброшен на дефолт'),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.all(12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final env = _env;
    final currentHost = env?.currentHost ?? '—';
    final defaultHost = env?.defaultHost ?? '—';
    final presets = env?.presets ?? const <DebugHostPreset>[];

    return DebugSection(
      title: 'Окружение',
      icon: Icons.cloud_outlined,
      children: [
        DebugTile(
          label: 'Текущий HOST',
          value: currentHost,
          hint: env?.isHostOverridden ?? false ? 'overridden' : 'default',
          monospace: true,
        ),
        DebugTile(
          label: 'HOST по умолчанию',
          value: defaultHost,
          monospace: true,
        ),
        const Divider(height: 1),
        if (presets.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 10, 14, 4),
            child: Text(
              'Пресеты',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          ...presets.map((p) {
            final isActive = p.url == currentHost;
            return InkWell(
              onTap: isActive ? null : () => _apply(p.url, label: p.label),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      isActive
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 18,
                      color: isActive ? Colors.greenAccent : Colors.white54,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            p.url,
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          const Divider(height: 1),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Кастомный URL',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customCtrl,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        hintText: 'https://...',
                        hintStyle: TextStyle(color: Colors.white38),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Color(0xff3A3A40)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.white54),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () {
                      final url = _customCtrl.text.trim();
                      if (url.isEmpty) return;
                      _apply(url);
                    },
                    child: const Text('Применить'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        DebugActionTile(
          label: 'Сбросить на дефолт',
          icon: Icons.restart_alt,
          subtitle: defaultHost,
          onTap: _reset,
        ),
      ],
    );
  }
}
