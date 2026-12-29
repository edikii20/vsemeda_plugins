import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:flutter/material.dart';

/// Все маршруты диплинков приложения (`DebugPanelHost.deeplinkTemplates`) и
/// поле для произвольной ссылки, в том числе цепочки экранов.
///
/// Тап по шаблону подставляет его в поле и выделяет первый `{параметр}` —
/// остаётся вписать значение и нажать «Открыть». Шаблон без параметров
/// запускается сразу кнопкой ▶.
class DeeplinkRoutesSection extends StatefulWidget {
  const DeeplinkRoutesSection({super.key});

  @override
  State<DeeplinkRoutesSection> createState() => _DeeplinkRoutesSectionState();
}

class _DeeplinkRoutesSectionState extends State<DeeplinkRoutesSection> {
  static final _placeholder = RegExp(r'\{[^}]*\}');

  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _fill(String template) {
    final placeholder = _placeholder.firstMatch(template);
    _ctrl.value = TextEditingValue(
      text: template,
      selection: placeholder == null
          ? TextSelection.collapsed(offset: template.length)
          : TextSelection(
              baseOffset: placeholder.start,
              extentOffset: placeholder.end,
            ),
    );
    _focus.requestFocus();
  }

  Future<void> _open(String link) async {
    final replay = DebugPanelGate.host?.replayDeeplink;
    final text = link.trim();
    if (replay == null || text.isEmpty) return;
    if (_placeholder.hasMatch(text)) {
      _toast('Заполните параметры в {…}');
      return;
    }
    final uri = Uri.tryParse(text);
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

  void _toast(String text) {
    if (!mounted) return;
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
    final templates = DebugPanelGate.host?.deeplinkTemplates ?? const [];

    return DebugSection(
      title: 'Маршруты (${templates.length})',
      icon: Icons.alt_route,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  focusNode: _focus,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontFamily: 'monospace',
                  ),
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  onSubmitted: _open,
                  decoration: const InputDecoration(
                    hintText: 'ссылка или цепочка: restaurants/restaurant/58',
                    hintStyle: TextStyle(color: Colors.white38, fontSize: 12),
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
                onPressed: () => _open(_ctrl.text),
                child: const Text('Открыть'),
              ),
            ],
          ),
        ),
        ...templates.map(
          (template) => _DeeplinkTemplateTile(
            template: template,
            canRun: !_placeholder.hasMatch(template),
            onTap: () => _fill(template),
            onRun: () => _open(template),
          ),
        ),
      ],
    );
  }
}

class _DeeplinkTemplateTile extends StatelessWidget {
  final String template;
  final bool canRun;
  final VoidCallback onTap;
  final VoidCallback onRun;

  const _DeeplinkTemplateTile({
    required this.template,
    required this.canRun,
    required this.onTap,
    required this.onRun,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.link, size: 14, color: Colors.white38),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                template,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontFamily: 'monospace',
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (canRun)
              IconButton(
                tooltip: 'Открыть',
                icon: const Icon(
                  Icons.play_arrow,
                  size: 16,
                  color: Colors.white54,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: onRun,
              ),
          ],
        ),
      ),
    );
  }
}
