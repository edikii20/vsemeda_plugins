import 'package:debug_panel/src/infrastructure/debug_buffers.dart';
import 'package:debug_panel/src/sections/logs_page.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:flutter/material.dart';

class LogsSection extends StatelessWidget {
  const LogsSection({super.key});

  void _open(BuildContext context, {Set<LogLevel>? levels}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LogsPage(initialLevels: levels),
        settings: const RouteSettings(name: '_debug_logs'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<LogEntry>>(
      valueListenable: DebugBuffers.logs,
      builder: (_, entries, _) {
        final counts = {for (final l in LogLevel.values) l: 0};
        for (final e in entries) {
          counts[e.level] = (counts[e.level] ?? 0) + 1;
        }
        final fatal = counts[LogLevel.fatal] ?? 0;
        final error = counts[LogLevel.error] ?? 0;
        final recent = entries.reversed.take(6).toList();

        return DebugSection(
          title: 'Логи (${entries.length})',
          icon: Icons.terminal,
          accent: fatal > 0
              ? const Color(0xffFF2D55)
              : (error > 0 ? const Color(0xffFF5252) : null),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Очистить',
                icon: const Icon(
                  Icons.delete_sweep_outlined,
                  color: Colors.white70,
                  size: 18,
                ),
                onPressed: DebugBuffers.logs.clear,
              ),
              IconButton(
                tooltip: 'Открыть',
                icon: const Icon(
                  Icons.open_in_new,
                  color: Colors.white70,
                  size: 18,
                ),
                onPressed: () => _open(context),
              ),
            ],
          ),
          children: [
            // ── Сводка по уровням ────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final l in LogLevel.values)
                    if ((counts[l] ?? 0) > 0)
                      _CountPill(level: l, count: counts[l]!),
                ],
              ),
            ),
            // ── Плашка тревоги для ошибок/крашей ─────────────────────
            if (fatal + error > 0)
              _AlertBanner(
                fatal: fatal,
                error: error,
                onTap: () =>
                    _open(context, levels: {LogLevel.error, LogLevel.fatal}),
              ),
            const DebugTileDivider(),
            // ── Последние записи ─────────────────────────────────────
            if (recent.isEmpty)
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Логов пока нет',
                  style: TextStyle(color: Colors.white54),
                ),
              )
            else
              ...recent.map((e) => _MiniRow(entry: e)),
            const DebugTileDivider(),
            DebugActionTile(
              label: 'Открыть логи',
              icon: Icons.arrow_forward,
              subtitle: '${entries.length} записей (≤ 500)',
              onTap: () => _open(context),
            ),
          ],
        );
      },
    );
  }
}

/// Пилюля-счётчик уровня в сводке.
class _CountPill extends StatelessWidget {
  final LogLevel level;
  final int count;

  const _CountPill({required this.level, required this.count});

  @override
  Widget build(BuildContext context) {
    final st = logLevelStyle(level);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: st.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: st.color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(st.icon, size: 12, color: st.color),
          const SizedBox(width: 5),
          Text(
            '${st.label} $count',
            style: TextStyle(
              color: st.color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Красная плашка «есть ошибки/краши» — тап открывает логи с фильтром.
class _AlertBanner extends StatelessWidget {
  final int fatal;
  final int error;
  final VoidCallback onTap;

  const _AlertBanner({
    required this.fatal,
    required this.error,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final crash = fatal > 0;
    final color = crash ? const Color(0xffFF2D55) : const Color(0xffFF5252);
    final parts = <String>[
      if (fatal > 0) 'крашей: $fatal',
      if (error > 0) 'ошибок: $error',
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
      child: Material(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: color.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Icon(
                  crash ? Icons.dangerous_outlined : Icons.error_outline,
                  size: 18,
                  color: color,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    parts.join(' · '),
                    style: TextStyle(
                      color: color,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  'показать',
                  style: TextStyle(
                    color: color.withValues(alpha: 0.9),
                    fontSize: 11,
                  ),
                ),
                Icon(Icons.chevron_right, size: 16, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Компактная строка последнего лога в карточке секции.
class _MiniRow extends StatelessWidget {
  final LogEntry entry;
  const _MiniRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final st = logLevelStyle(entry.level);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Row(
        children: [
          Icon(st.icon, size: 13, color: st.color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              entry.message,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11.5,
                fontFamily: 'monospace',
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (entry.source != null) ...[
            const SizedBox(width: 8),
            Text(
              entry.source!,
              style: const TextStyle(color: Colors.white38, fontSize: 10),
            ),
          ],
        ],
      ),
    );
  }
}
