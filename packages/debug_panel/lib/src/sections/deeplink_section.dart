import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_storage/get_storage.dart';

const _historyKey = 'debug_deeplink_history';

/// Секция показывает историю последних диплинков, записанных
/// `DebugDeeplinkRecorder` (приложение должно вызывать его на входящих URI).
/// Реплей выполняется через `DebugPanelHost.replayDeeplink` — если хост его
/// не предоставил, тап по элементу лишь копирует URL.
class DeeplinkSection extends StatefulWidget {
  const DeeplinkSection({super.key});

  @override
  State<DeeplinkSection> createState() => _DeeplinkSectionState();
}

class _DeeplinkSectionState extends State<DeeplinkSection> {
  final _box = GetStorage();

  List<String> _readHistory() {
    final raw = _box.read<List<dynamic>>(_historyKey);
    if (raw == null) return const [];
    return raw.map((e) => e.toString()).toList();
  }

  Future<void> _replay(String url) async {
    final replay = DebugPanelGate.host?.replayDeeplink;
    if (replay == null) {
      _toast('Реплей недоступен — хост не подключил replayDeeplink');
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null) {
      _toast('Невалидный URI');
      return;
    }
    try {
      await replay(uri);
      _toast('Deeplink выполнен');
    } on Object catch (e) {
      _toast('Ошибка: $e');
    }
  }

  Future<void> _copy(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    _toast('Скопировано');
  }

  Future<void> _clearHistory() async {
    await _box.remove(_historyKey);
    if (!mounted) return;
    setState(() {});
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        duration: const Duration(milliseconds: 1500),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final history = _readHistory();

    return DebugSection(
      title: 'История диплинков (${history.length})',
      icon: Icons.link,
      trailing: history.isEmpty
          ? null
          : IconButton(
              tooltip: 'Очистить',
              icon: const Icon(
                Icons.delete_sweep_outlined,
                color: Colors.white70,
                size: 18,
              ),
              onPressed: _clearHistory,
            ),
      children: [
        if (history.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Text(
              'История пуста. Сюда попадут URI, которые приходят '
              'в DeeplinkRouter.handle().',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          )
        else
          ...history.map(
            (url) => InkWell(
              onTap: () => _replay(url),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.history, size: 14, color: Colors.white38),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        url,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontFamily: 'monospace',
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Скопировать',
                      icon: const Icon(
                        Icons.content_copy,
                        size: 14,
                        color: Colors.white38,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => _copy(url),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
