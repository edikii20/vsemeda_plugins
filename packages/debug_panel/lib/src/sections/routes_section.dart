import 'dart:convert';

import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/infrastructure/debug_buffers.dart';
import 'package:debug_panel/src/infrastructure/debug_navigator_observer.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _accentGreen = Color(0xff34D399);
const _accentOrange = Color(0xffFB923C);
const _accentBlue = Color(0xff60A5FA);
const _accentRed = Color(0xffF87171);

bool _isDebugRouteName(String name) => name.startsWith('_debug_');

class RoutesSection extends StatelessWidget {
  const RoutesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final stack =
        (DebugPanelGate.host?.routeStack?.stackNames ?? const <String>[])
            .where((name) => !_isDebugRouteName(name))
            .toList();

    return Column(
      children: [
        // ── Current stack — компактный список без раскрытия ───────
        if (DebugPanelGate.host?.routeStack != null)
          DebugSection(
            title: 'Текущий стек',
            icon: Icons.layers_outlined,
            children: [
              if (stack.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Стек пуст',
                    style: TextStyle(color: Colors.white54),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 8, 12, 10),
                  child: Column(
                    children: List.generate(stack.length, (i) {
                      final isTop = i == 0;
                      final isLast = i == stack.length - 1;
                      final name = stack[stack.length - 1 - i];
                      return _StackRow(
                        depth: i,
                        isTop: isTop,
                        isLast: isLast,
                        name: name,
                      );
                    }),
                  ),
                ),
            ],
          ),
        // ── Navigation history — каждая строка раскрывается ────────
        ValueListenableBuilder<List<NavigationEntry>>(
          valueListenable: DebugNavigatorObserver.history,
          builder: (_, entries, _) {
            final recent = entries.reversed.toList();
            return DebugSection(
              title: 'История (${entries.length})',
              icon: Icons.history,
              trailing: IconButton(
                tooltip: 'Очистить',
                icon: const Icon(
                  Icons.delete_sweep_outlined,
                  color: Colors.white70,
                  size: 18,
                ),
                onPressed: DebugNavigatorObserver.history.clear,
              ),
              children: [
                if (recent.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Переходов пока нет',
                      style: TextStyle(color: Colors.white54),
                    ),
                  )
                else
                  ...recent
                      .take(20)
                      .map((e) => _HistoryRow(key: ValueKey(e), entry: e)),
                if (recent.length > 20)
                  DebugActionTile(
                    label: 'Показать всю историю',
                    icon: Icons.expand_more,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _RouteHistoryPage(),
                        settings: const RouteSettings(
                          name: '_debug_route_history',
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Простая строка стека: круг + линия + имя + TOP/−N.
class _StackRow extends StatelessWidget {
  final int depth;
  final bool isTop;
  final bool isLast;
  final String name;

  const _StackRow({
    required this.depth,
    required this.isTop,
    required this.isLast,
    required this.name,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isTop ? _accentGreen : Colors.white38;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: isTop ? _accentGreen : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(color: accent, width: 2),
                  ),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 2, color: Colors.white12)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: 4, top: 8, bottom: isLast ? 0 : 8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isTop
                      ? _accentGreen.withValues(alpha: 0.08)
                      : Colors.white.withValues(alpha: 0.02),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isTop
                        ? _accentGreen.withValues(alpha: 0.3)
                        : const Color(0xff2D2D38),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: TextStyle(
                          color: isTop ? _accentGreen : Colors.white,
                          fontSize: isTop ? 13.5 : 12.5,
                          fontWeight: isTop ? FontWeight.w600 : FontWeight.w500,
                          fontFamily: 'monospace',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isTop)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: _accentGreen.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'TOP',
                          style: TextStyle(
                            color: _accentGreen,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      )
                    else
                      Text(
                        '−$depth',
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 10,
                          fontFamily: 'monospace',
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

(IconData, Color, String) _kindStyle(NavigationKind k) {
  switch (k) {
    case NavigationKind.push:
      return (Icons.arrow_outward, _accentGreen, 'push');
    case NavigationKind.pop:
      return (Icons.subdirectory_arrow_left, _accentOrange, 'pop');
    case NavigationKind.replace:
      return (Icons.swap_horiz, _accentBlue, 'replace');
    case NavigationKind.remove:
      return (Icons.close, _accentRed, 'remove');
  }
}

/// Robust JSON-конвертер для произвольных моделей. Поддерживает примитивы,
/// списки, мапы, DateTime, Duration, Enum, плюс попытку вызвать `toJson()`
/// у пользовательских классов. Всё, что не получилось распарсить, превращается
/// в `value.toString()`.
Object? _toEncodable(dynamic value) {
  if (value == null) return null;
  if (value is num || value is bool || value is String) return value;
  if (value is DateTime) return value.toIso8601String();
  if (value is Duration) return value.toString();
  if (value is Enum) return value.name;
  if (value is List) return value.map(_toEncodable).toList();
  if (value is Map) {
    final out = <String, dynamic>{};
    value.forEach((k, v) => out[k.toString()] = _toEncodable(v));
    return out;
  }
  try {
    return jsonDecode(jsonEncode(value));
  } on Object catch (_) {}
  return value.toString();
}

String _formatArgsJson(dynamic args) {
  if (args == null) return 'null';
  try {
    final encoded = _toEncodable(args);
    return const JsonEncoder.withIndent('  ').convert(encoded);
  } on Object {
    return args.toString();
  }
}

/// Одна строка истории навигации с возможностью раскрытия для просмотра
/// деталей перехода.
class _HistoryRow extends StatefulWidget {
  final NavigationEntry entry;
  const _HistoryRow({required this.entry, super.key});

  @override
  State<_HistoryRow> createState() => _HistoryRowState();
}

class _HistoryRowState extends State<_HistoryRow> {
  bool _expanded = false;

  /// Логи `Get.log`, попавшие в окно вокруг события навигации.
  /// 50ms до — на случай, если binding отработал чуть раньше, чем сработал
  /// observer. 1500ms после — типичное окно асинхронной инициализации
  /// контроллеров через `Get.put`/`Get.lazyPut`.
  List<GetxLogEntry> _bindingLogs() {
    final start = widget.entry.time.subtract(const Duration(milliseconds: 50));
    final end = widget.entry.time.add(const Duration(milliseconds: 1500));
    return DebugBuffers.getxLogs.value
        .where((log) => log.time.isAfter(start) && log.time.isBefore(end))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final (icon, color, label) = _kindStyle(e.kind);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _expanded = !_expanded),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Compact line ──────────────────────────────────────
              Row(
                children: [
                  SizedBox(
                    width: 54,
                    child: Text(
                      _formatTime(e.time),
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 10,
                        fontFamily: 'monospace',
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: color.withValues(alpha: 0.32)),
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, size: 13, color: color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              label,
                              style: TextStyle(
                                color: color,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                            if (e.args != null) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.data_object,
                                size: 10,
                                color: Colors.white24,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                e.from ?? '—',
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 11.5,
                                  fontFamily: 'monospace',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 4),
                              child: Icon(
                                Icons.arrow_right_alt,
                                size: 14,
                                color: Colors.white38,
                              ),
                            ),
                            Flexible(
                              child: Text(
                                e.to ?? '—',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  fontFamily: 'monospace',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(
                      Icons.expand_more,
                      size: 16,
                      color: Colors.white38,
                    ),
                  ),
                ],
              ),
              // ── Expanded details ──────────────────────────────────
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeInOut,
                alignment: Alignment.topCenter,
                child: _expanded
                    ? _ExpandedDetails(entry: e, bindingLogs: _bindingLogs())
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExpandedDetails extends StatelessWidget {
  final NavigationEntry entry;
  final List<GetxLogEntry> bindingLogs;

  const _ExpandedDetails({required this.entry, required this.bindingLogs});

  Future<void> _copy(BuildContext context, String label, String v) async {
    await Clipboard.setData(ClipboardData(text: v));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Скопировано: $label'),
        duration: const Duration(milliseconds: 1200),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final argsJson = _formatArgsJson(entry.args);
    final argsType = entry.args == null
        ? '—'
        : entry.args.runtimeType.toString();

    return Padding(
      padding: const EdgeInsets.fromLTRB(64, 8, 0, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DetailBlock(
            label: 'аргументы',
            meta: argsType,
            content: argsJson,
            onCopy: argsJson == 'null'
                ? null
                : () => _copy(context, 'аргументы', argsJson),
          ),
          const SizedBox(height: 6),
          _DetailBlock(
            label: 'биндинги',
            meta: bindingLogs.isEmpty
                ? 'GetX-логи не записаны в окне ±1.5с'
                : '${bindingLogs.length} событий из Get.log',
            content: bindingLogs.isEmpty
                ? '(нет данных)'
                : bindingLogs
                      .map((l) {
                        final prefix = l.isError ? '✕' : '·';
                        return '$prefix ${l.text}';
                      })
                      .join('\n'),
            onCopy: bindingLogs.isEmpty
                ? null
                : () => _copy(
                    context,
                    'биндинги',
                    bindingLogs.map((l) => l.text).join('\n'),
                  ),
          ),
        ],
      ),
    );
  }
}

class _DetailBlock extends StatelessWidget {
  final String label;
  final String? meta;
  final String content;
  final VoidCallback? onCopy;

  const _DetailBlock({
    required this.label,
    required this.content,
    this.meta,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xff2D2D38)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 4, 4),
            child: Row(
              children: [
                Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                if (meta != null) ...[
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      meta!,
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 10,
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                if (onCopy != null)
                  IconButton(
                    iconSize: 14,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: const Icon(
                      Icons.copy_outlined,
                      color: Colors.white38,
                    ),
                    onPressed: onCopy,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: SelectableText(
              content,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontFamily: 'monospace',
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteHistoryPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xff0F0F12),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xff0F0F12),
          elevation: 0,
          foregroundColor: Colors.white,
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('История навигации'),
          actions: [
            IconButton(
              icon: const Icon(Icons.copy),
              tooltip: 'Скопировать всё',
              onPressed: () async {
                final txt = DebugNavigatorObserver.history.value.reversed
                    .map(
                      (e) =>
                          '${e.time.toIso8601String()}  ${e.kind.name.padRight(8)} ${e.from ?? "—"} → ${e.to ?? "—"}',
                    )
                    .join('\n');
                await Clipboard.setData(ClipboardData(text: txt));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('История скопирована'),
                    behavior: SnackBarBehavior.floating,
                    margin: EdgeInsets.all(12),
                  ),
                );
              },
            ),
          ],
        ),
        body: ValueListenableBuilder<List<NavigationEntry>>(
          valueListenable: DebugNavigatorObserver.history,
          builder: (_, entries, _) {
            final recent = entries.reversed.toList();
            return ListView.separated(
              itemCount: recent.length,
              padding: const EdgeInsets.symmetric(vertical: 6),
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: Color(0xff1B1B1F)),
              itemBuilder: (_, i) {
                final e = recent[i];
                return Container(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: _HistoryRow(key: ValueKey(e), entry: e),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

String _formatTime(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}
