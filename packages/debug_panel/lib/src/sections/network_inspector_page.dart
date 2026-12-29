import 'package:debug_panel/src/infrastructure/debug_buffers.dart';
import 'package:debug_panel/src/sections/network_detail_page.dart';
import 'package:debug_panel/src/sections/network_style.dart';
import 'package:flutter/material.dart';

class NetworkInspectorPage extends StatefulWidget {
  const NetworkInspectorPage({super.key});

  @override
  State<NetworkInspectorPage> createState() => _NetworkInspectorPageState();
}

class _NetworkInspectorPageState extends State<NetworkInspectorPage> {
  /// Активные группы статусов. Пустое множество = ничего не показываем
  /// (так же, как в фильтре логов).
  Set<NetStatusGroup> _statuses = NetStatusGroup.values.toSet();

  /// Активные методы. `null` — фильтр по методу не задан (все методы).
  /// Как только пользователь снимает хотя бы один — множество становится
  /// явным.
  Set<String>? _methods;

  String _query = '';
  final _searchCtrl = TextEditingController();

  bool get _hasFilters =>
      _statuses.length != NetStatusGroup.values.length || _methods != null;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matches(NetworkEntry e) {
    if (!_statuses.contains(networkStatusGroup(e))) return false;
    if (_methods != null && !_methods!.contains(e.method.toUpperCase())) {
      return false;
    }
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return e.url.toLowerCase().contains(q) ||
        (e.label?.toLowerCase().contains(q) ?? false) ||
        e.method.toLowerCase().contains(q) ||
        (e.statusCode?.toString().contains(q) ?? false);
  }

  Map<NetStatusGroup, int> _countByStatus(List<NetworkEntry> entries) {
    final m = {for (final g in NetStatusGroup.values) g: 0};
    for (final e in entries) {
      final g = networkStatusGroup(e);
      m[g] = (m[g] ?? 0) + 1;
    }
    return m;
  }

  /// Методы, встречающиеся в буфере, + уже выбранные (чтобы чип не исчезал,
  /// пока фильтр по нему активен). Порядок — [kNetworkMethodOrder], остальные
  /// по алфавиту.
  List<String> _knownMethods(Map<String, int> counts) {
    return {...counts.keys, ...?_methods}.toList()..sort((a, b) {
      final ia = kNetworkMethodOrder.indexOf(a);
      final ib = kNetworkMethodOrder.indexOf(b);
      if (ia == -1 && ib == -1) return a.compareTo(b);
      if (ia == -1) return 1;
      if (ib == -1) return -1;
      return ia.compareTo(ib);
    });
  }

  Map<String, int> _countByMethod(List<NetworkEntry> entries) {
    final m = <String, int>{};
    for (final e in entries) {
      final k = e.method.toUpperCase();
      m[k] = (m[k] ?? 0) + 1;
    }
    return m;
  }

  void _toggleStatus(NetStatusGroup g) {
    setState(() {
      if (_statuses.contains(g)) {
        _statuses.remove(g);
      } else {
        _statuses.add(g);
      }
    });
  }

  void _toggleMethod(String method, List<String> known) {
    setState(() {
      final current = _methods ?? known.toSet();
      if (current.contains(method)) {
        current.remove(method);
      } else {
        current.add(method);
      }
      // Все методы выбраны — возвращаемся к «фильтр не задан».
      _methods = current.length == known.length ? null : current;
    });
  }

  void _resetFilters() {
    setState(() {
      _statuses = NetStatusGroup.values.toSet();
      _methods = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: kNetBg,
        appBarTheme: const AppBarTheme(
          backgroundColor: kNetBg,
          elevation: 0,
          foregroundColor: Colors.white,
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Сеть'),
          actions: [
            ValueListenableBuilder<List<NetworkEntry>>(
              valueListenable: DebugBuffers.network,
              builder: (_, _, _) {
                final paused = DebugBuffers.network.paused;
                return IconButton(
                  tooltip: paused ? 'Продолжить' : 'Пауза',
                  icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                  onPressed: () =>
                      DebugBuffers.network.setPaused(paused: !paused),
                );
              },
            ),
            IconButton(
              tooltip: 'Очистить',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: DebugBuffers.network.clear,
            ),
          ],
        ),
        body: ValueListenableBuilder<List<NetworkEntry>>(
          valueListenable: DebugBuffers.network,
          builder: (_, entries, _) {
            final statusCounts = _countByStatus(entries);
            final methodCounts = _countByMethod(entries);
            final methods = _knownMethods(methodCounts);
            final filtered = entries.reversed.where(_matches).toList();

            return Column(
              children: [
                _searchField(),
                _statusBar(statusCounts),
                _methodBar(methods, methodCounts),
                _summaryLine(filtered.length, entries.length),
                const Divider(height: 1, color: kNetBorder),
                Expanded(
                  child: filtered.isEmpty
                      ? _emptyState(entries.isEmpty)
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (_, i) => _NetworkRow(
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

  void _openDetails(NetworkEntry e) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NetworkDetailPage(entry: e),
        settings: const RouteSettings(name: '_debug_network_detail'),
      ),
    );
  }

  Widget _searchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: TextField(
        controller: _searchCtrl,
        style: const TextStyle(color: Colors.white, fontSize: 13),
        onChanged: (v) => setState(() => _query = v),
        decoration: InputDecoration(
          hintText: 'Поиск: описание / URL / метод / статус',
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
          fillColor: kNetCard,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: kNetBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Colors.white54),
          ),
        ),
      ),
    );
  }

  Widget _statusBar(Map<NetStatusGroup, int> counts) {
    return _FilterRow(
      label: 'Статус',
      children: [
        for (final g in NetStatusGroup.values)
          _FilterChip(
            label: netStatusStyle(g).label,
            icon: netStatusStyle(g).icon,
            color: netStatusStyle(g).color,
            count: counts[g] ?? 0,
            selected: _statuses.contains(g),
            onTap: () => _toggleStatus(g),
          ),
      ],
    );
  }

  Widget _methodBar(List<String> methods, Map<String, int> counts) {
    if (methods.isEmpty) return const SizedBox.shrink();
    return _FilterRow(
      label: 'Метод',
      children: [
        for (final m in methods)
          _FilterChip(
            label: m,
            color: networkMethodColor(m),
            count: counts[m] ?? 0,
            selected: _methods?.contains(m) ?? true,
            mono: true,
            onTap: () => _toggleMethod(m, methods),
          ),
      ],
    );
  }

  Widget _summaryLine(int shown, int total) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
      child: Row(
        children: [
          Text(
            'Показано $shown из $total',
            style: const TextStyle(color: Colors.white38, fontSize: 11),
          ),
          const Spacer(),
          if (_hasFilters)
            GestureDetector(
              onTap: _resetFilters,
              child: const Text(
                'сбросить фильтры',
                style: TextStyle(
                  color: kNetLink,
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
            trulyEmpty ? Icons.cloud_off_outlined : Icons.filter_alt_off,
            color: Colors.white24,
            size: 40,
          ),
          const SizedBox(height: 10),
          Text(
            trulyEmpty ? 'Запросов пока нет' : 'Ничего не найдено',
            style: const TextStyle(color: Colors.white38, fontSize: 13),
          ),
          if (!trulyEmpty && _hasFilters) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _resetFilters,
              child: const Text(
                'сбросить фильтры',
                style: TextStyle(
                  color: kNetLink,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Строка фильтра: подпись слева + горизонтально скроллящиеся чипы.
class _FilterRow extends StatelessWidget {
  final String label;
  final List<Widget> children;

  const _FilterRow({required this.label, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 62,
            child: Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Text(
                label.toUpperCase(),
                style: const TextStyle(
                  color: Colors.white38,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 12),
              child: Row(
                children: [
                  for (final c in children)
                    Padding(padding: const EdgeInsets.only(right: 6), child: c),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Чип фильтра со счётчиком: активный — в цвете группы, неактивный —
/// приглушённый.
class _FilterChip extends StatelessWidget {
  final String label;
  final Color color;
  final int count;
  final bool selected;
  final IconData? icon;
  final bool mono;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.color,
    required this.count,
    required this.selected,
    required this.onTap,
    this.icon,
    this.mono = false,
  });

  @override
  Widget build(BuildContext context) {
    final empty = count == 0;
    final fg = selected
        ? (empty ? color.withValues(alpha: 0.55) : color)
        : Colors.white38;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.16) : kNetCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? color.withValues(alpha: 0.9) : kNetBorder,
            width: selected ? 1.2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: fg),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: mono ? 0.4 : 0.3,
                fontFamily: mono ? 'monospace' : null,
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? color.withValues(alpha: 0.22)
                    : Colors.white10,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: fg,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Строка запроса в списке.
class _NetworkRow extends StatelessWidget {
  final NetworkEntry entry;
  final VoidCallback onTap;

  const _NetworkRow({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final group = networkStatusGroup(entry);
    final color = netStatusStyle(group).color;
    final uri = Uri.tryParse(entry.url);
    final path = (uri?.path.isNotEmpty ?? false) ? uri!.path : entry.url;
    final host = uri?.host ?? '';
    final ms = entry.duration?.inMilliseconds;
    final label = entry.label;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: entry.isError ? color.withValues(alpha: 0.07) : kNetCard,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 3, color: color),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _StatusPill(entry: entry),
                            const SizedBox(width: 6),
                            _MethodBadge(method: entry.method),
                            const Spacer(),
                            Text(
                              _formatTime(entry.startedAt),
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
                          path,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontFamily: 'monospace',
                            height: 1.3,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (label != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            label,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 11.5,
                              height: 1.3,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            if (host.isNotEmpty) ...[
                              Flexible(
                                child: Text(
                                  host,
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 10.5,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const _Dot(),
                            ],
                            Text(
                              ms == null ? '— ms' : '$ms ms',
                              style: TextStyle(
                                color: (ms != null && ms >= kNetSlowMs)
                                    ? kNetSlowColor
                                    : Colors.white38,
                                fontSize: 10.5,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            if (entry.fault != null) ...[
                              const _Dot(),
                              Flexible(
                                child: Text(
                                  entry.fault!,
                                  style: const TextStyle(
                                    color: Colors.orangeAccent,
                                    fontSize: 10.5,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (entry.errorMessage != null) ...[
                          const SizedBox(height: 5),
                          Text(
                            entry.errorMessage!,
                            style: TextStyle(
                              color: color.withValues(alpha: 0.9),
                              fontSize: 10.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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

/// Пилюля с HTTP-кодом / `ERR` / `…`.
class _StatusPill extends StatelessWidget {
  final NetworkEntry entry;
  const _StatusPill({required this.entry});

  @override
  Widget build(BuildContext context) {
    final color = networkStatusColor(entry);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        networkStatusLabel(entry),
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _MethodBadge extends StatelessWidget {
  final String method;
  const _MethodBadge({required this.method});

  @override
  Widget build(BuildContext context) {
    final color = networkMethodColor(method);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        method.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 5),
      child: Text('·', style: TextStyle(color: Colors.white24, fontSize: 11)),
    );
  }
}

String _formatTime(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}
