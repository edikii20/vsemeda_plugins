import 'package:debug_panel/src/infrastructure/debug_buffers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ── Палитра ──────────────────────────────────────────────────────────────
const _kBg = Color(0xff0F0F12);
const _kCard = Color(0xff17171C);
const _kBorder = Color(0xff2A2A30);

/// Стиль уровня лога: цвет, короткая метка и иконка. Единая точка правды для
/// секции и страницы.
class LogLevelStyle {
  final Color color;
  final String label;
  final IconData icon;
  const LogLevelStyle(this.color, this.label, this.icon);
}

LogLevelStyle logLevelStyle(LogLevel l) {
  switch (l) {
    case LogLevel.debug:
      return const LogLevelStyle(Color(0xff8A8A93), 'DEBUG', Icons.code);
    case LogLevel.info:
      return const LogLevelStyle(Color(0xff4FC3F7), 'INFO', Icons.info_outline);
    case LogLevel.warning:
      return const LogLevelStyle(
        Color(0xffFFB74D),
        'WARN',
        Icons.warning_amber_rounded,
      );
    case LogLevel.error:
      return const LogLevelStyle(
        Color(0xffFF5252),
        'ERROR',
        Icons.error_outline,
      );
    case LogLevel.fatal:
      return const LogLevelStyle(
        Color(0xffFF2D55),
        'CRASH',
        Icons.dangerous_outlined,
      );
  }
}

/// Лёгкая подсветка фона строки — ошибки/краши выделяются, чтобы бросались
/// в глаза в потоке логов.
Color _rowBg(LogLevel l) {
  switch (l) {
    case LogLevel.fatal:
      return const Color(0x1FFF2D55);
    case LogLevel.error:
      return const Color(0x14FF5252);
    case LogLevel.warning:
      return const Color(0x0FFFB74D);
    default:
      return _kCard;
  }
}

Map<LogLevel, int> _countByLevel(List<LogEntry> entries) {
  final m = {for (final l in LogLevel.values) l: 0};
  for (final e in entries) {
    m[e.level] = (m[e.level] ?? 0) + 1;
  }
  return m;
}

class LogsPage extends StatefulWidget {
  /// С какими уровнями открыть страницу (напр. только ошибки из секции).
  /// null — все уровни.
  final Set<LogLevel>? initialLevels;

  const LogsPage({super.key, this.initialLevels});

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  late Set<LogLevel> _enabledLevels;
  String _query = '';
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _enabledLevels = widget.initialLevels != null
        ? {...widget.initialLevels!}
        : LogLevel.values.toSet();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matches(LogEntry e) {
    if (!_enabledLevels.contains(e.level)) return false;
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return e.message.toLowerCase().contains(q) ||
        (e.source?.toLowerCase().contains(q) ?? false) ||
        (e.stackTrace?.toLowerCase().contains(q) ?? false);
  }

  Future<void> _openDetails(LogEntry e) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _LogDetailPage(entry: e),
        settings: const RouteSettings(name: '_debug_log_detail'),
      ),
    );
  }

  Future<void> _copyVisible(List<LogEntry> entries) async {
    final text = entries
        .map((e) {
          final st = logLevelStyle(e.level);
          final src = e.source == null ? '' : ' <${e.source}>';
          final stack = e.hasStack ? '\n${e.stackTrace}' : '';
          return '[${st.label}]$src ${_formatTime(e.time)}  ${e.message}$stack';
        })
        .join('\n\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Скопировано записей: ${entries.length}'),
        duration: const Duration(milliseconds: 1400),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: _kBg,
        appBarTheme: const AppBarTheme(
          backgroundColor: _kBg,
          elevation: 0,
          foregroundColor: Colors.white,
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Логи'),
          actions: [
            ValueListenableBuilder<List<LogEntry>>(
              valueListenable: DebugBuffers.logs,
              builder: (_, entries, _) {
                final visible = entries.reversed.where(_matches).toList();
                return IconButton(
                  tooltip: 'Скопировать показанные',
                  icon: const Icon(Icons.copy_all),
                  onPressed: visible.isEmpty
                      ? null
                      : () => _copyVisible(visible),
                );
              },
            ),
            ValueListenableBuilder<List<LogEntry>>(
              valueListenable: DebugBuffers.logs,
              builder: (_, _, _) {
                final paused = DebugBuffers.logs.paused;
                return IconButton(
                  tooltip: paused ? 'Продолжить' : 'Пауза',
                  icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                  onPressed: () => DebugBuffers.logs.setPaused(paused: !paused),
                );
              },
            ),
            IconButton(
              tooltip: 'Очистить',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: DebugBuffers.logs.clear,
            ),
          ],
        ),
        body: ValueListenableBuilder<List<LogEntry>>(
          valueListenable: DebugBuffers.logs,
          builder: (_, entries, _) {
            final counts = _countByLevel(entries);
            final filtered = entries.reversed.where(_matches).toList();
            return Column(
              children: [
                _searchField(),
                _filterBar(counts),
                _summaryLine(filtered.length, entries.length),
                const Divider(height: 1, color: _kBorder),
                Expanded(
                  child: filtered.isEmpty
                      ? _emptyState(entries.isEmpty)
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (_, i) => _LogRow(
                            entry: filtered[i],
                            onTap: () => _openDetails(filtered[i]),
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _searchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: TextField(
        controller: _searchCtrl,
        style: const TextStyle(color: Colors.white, fontSize: 13),
        onChanged: (v) => setState(() => _query = v),
        decoration: InputDecoration(
          hintText: 'Поиск: сообщение / источник / стек',
          hintStyle: const TextStyle(color: Colors.white38),
          prefixIcon: const Icon(Icons.search, color: Colors.white38, size: 18),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(
                    Icons.close,
                    color: Colors.white38,
                    size: 18,
                  ),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _query = '');
                  },
                ),
          isDense: true,
          filled: true,
          fillColor: _kCard,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _kBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Colors.white54),
          ),
        ),
      ),
    );
  }

  Widget _filterBar(Map<LogLevel, int> counts) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          for (final l in LogLevel.values)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _LevelChip(
                level: l,
                count: counts[l] ?? 0,
                selected: _enabledLevels.contains(l),
                onTap: () => setState(() {
                  if (_enabledLevels.contains(l)) {
                    _enabledLevels.remove(l);
                  } else {
                    _enabledLevels.add(l);
                  }
                }),
              ),
            ),
        ],
      ),
    );
  }

  Widget _summaryLine(int shown, int total) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
      child: Row(
        children: [
          Text(
            'Показано $shown из $total',
            style: const TextStyle(color: Colors.white38, fontSize: 11),
          ),
          const Spacer(),
          if (_enabledLevels.length != LogLevel.values.length)
            GestureDetector(
              onTap: () =>
                  setState(() => _enabledLevels = LogLevel.values.toSet()),
              child: const Text(
                'сбросить фильтр',
                style: TextStyle(
                  color: Color(0xffA48BFF),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _emptyState(bool trulyEmpty) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            trulyEmpty ? Icons.check_circle_outline : Icons.filter_alt_off,
            color: Colors.white24,
            size: 40,
          ),
          const SizedBox(height: 10),
          Text(
            trulyEmpty ? 'Логов пока нет' : 'Ничего не найдено',
            style: const TextStyle(color: Colors.white38, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// Фильтр-чип уровня со счётчиком.
class _LevelChip extends StatelessWidget {
  final LogLevel level;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _LevelChip({
    required this.level,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final st = logLevelStyle(level);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? st.color.withValues(alpha: 0.18) : _kCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? st.color : _kBorder,
            width: selected ? 1.2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              st.icon,
              size: 13,
              color: selected ? st.color : Colors.white38,
            ),
            const SizedBox(width: 5),
            Text(
              st.label,
              style: TextStyle(
                color: selected ? st.color : Colors.white54,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? st.color.withValues(alpha: 0.25)
                    : Colors.white10,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: selected ? st.color : Colors.white38,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Строка лога в списке.
class _LogRow extends StatelessWidget {
  final LogEntry entry;
  final VoidCallback onTap;

  const _LogRow({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final st = logLevelStyle(entry.level);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: _rowBg(entry.level),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 3, color: st.color),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _LevelPill(style: st),
                            if (entry.source != null) ...[
                              const SizedBox(width: 6),
                              Flexible(
                                child: _SourceTag(source: entry.source!),
                              ),
                            ],
                            const Spacer(),
                            Text(
                              _formatTime(entry.time),
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 10.5,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          entry.message,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontFamily: 'monospace',
                            height: 1.35,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (entry.hasStack) ...[
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              const Icon(
                                Icons.account_tree_outlined,
                                size: 12,
                                color: Colors.white38,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'стек вызовов',
                                style: TextStyle(
                                  color: st.color.withValues(alpha: 0.8),
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: Colors.white24,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LevelPill extends StatelessWidget {
  final LogLevelStyle style;
  const _LevelPill({required this.style});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: style.color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 11, color: style.color),
          const SizedBox(width: 4),
          Text(
            style.label,
            style: TextStyle(
              color: style.color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceTag extends StatelessWidget {
  final String source;
  const _SourceTag({required this.source});

  @override
  Widget build(BuildContext context) {
    return Text(
      source,
      style: const TextStyle(
        color: Colors.white38,
        fontSize: 10.5,
        fontWeight: FontWeight.w500,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _LogDetailPage extends StatelessWidget {
  final LogEntry entry;
  const _LogDetailPage({required this.entry});

  Future<void> _copyAll(BuildContext context) async {
    final st = logLevelStyle(entry.level);
    final src = entry.source == null ? '' : ' <${entry.source}>';
    final txt =
        '[${st.label}]$src ${entry.time.toIso8601String()}\n'
        '${entry.message}'
        '${entry.hasStack ? '\n\n${entry.stackTrace}' : ''}';
    await Clipboard.setData(ClipboardData(text: txt));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Лог скопирован'),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.all(12),
      ),
    );
  }

  Future<void> _copyText(
    BuildContext context,
    String text,
    String label,
  ) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label скопирован'),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = logLevelStyle(entry.level);
    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: _kBg,
        appBarTheme: const AppBarTheme(
          backgroundColor: _kBg,
          elevation: 0,
          foregroundColor: Colors.white,
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text('${st.label} · ${_formatTime(entry.time)}'),
          actions: [
            IconButton(
              tooltip: 'Скопировать всё',
              icon: const Icon(Icons.copy),
              onPressed: () => _copyAll(context),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Row(
              children: [
                _LevelPill(style: st),
                if (entry.source != null) ...[
                  const SizedBox(width: 8),
                  _SourceTag(source: entry.source!),
                ],
                const Spacer(),
                Text(
                  entry.time.toIso8601String(),
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _block(
              context,
              title: 'СООБЩЕНИЕ',
              text: entry.message,
              color: st.color,
            ),
            if (entry.hasStack) ...[
              const SizedBox(height: 14),
              _block(
                context,
                title: 'СТЕК ВЫЗОВОВ',
                text: entry.stackTrace!,
                mono: true,
                muted: true,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _block(
    BuildContext context, {
    required String title,
    required String text,
    Color? color,
    bool mono = false,
    bool muted = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
              ),
            ),
            const Spacer(),
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => _copyText(
                context,
                text,
                title == 'СТЕК ВЫЗОВОВ' ? 'Стек' : 'Текст',
              ),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.copy, size: 15, color: Colors.white54),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _kCard,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _kBorder),
          ),
          child: SelectableText(
            text,
            style: TextStyle(
              color: muted ? Colors.white70 : (color ?? Colors.white),
              fontSize: mono ? 11.5 : 13,
              fontFamily: mono ? 'monospace' : 'monospace',
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

String _formatTime(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}.${t.millisecond.toString().padLeft(3, '0')}';
}
