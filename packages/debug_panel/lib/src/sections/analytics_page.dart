import 'dart:convert';

import 'package:debug_panel/src/infrastructure/debug_buffers.dart';
import 'package:debug_panel/src/widgets/json_tree_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Открыть детальную карточку конкретного события. Используется
/// realtime-тостами, чтобы по тапу на бабл показать событие целиком.
Future<void> openAnalyticsEntryDetail(AnalyticsEntry entry) async {
  await Get.to<void>(
    () => _AnalyticsDetailPage(entry: entry),
    routeName: '_debug_analytics_detail',
  );
}

// Палитра секции — держим в одном месте, чтобы список и деталка были едины.
const _kBg = Color(0xff0F0F12);
const _kCard = Color(0xff1B1B1F);
const _kBorder = Color(0xff2A2A30);
const _kEcom = Color(0xff34D399); // акцент e-commerce
const _kRegular = Color(0xffA48BFF); // акцент обычного события

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key});

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  String _query = '';

  /// Показывать ли e-commerce события. Активен — выводим их, неактивен —
  /// скрываем (обычные события видны всегда).
  bool _showECommerce = true;
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matches(AnalyticsEntry e) {
    if (!_showECommerce && e.isECommerce) return false;
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return e.eventName.toLowerCase().contains(q) ||
        e.eventClass.toLowerCase().contains(q) ||
        (e.screen?.toLowerCase().contains(q) ?? false) ||
        e.destinations.any((d) => d.toLowerCase().contains(q)) ||
        e.data.toString().toLowerCase().contains(q);
  }

  Future<void> _openDetails(AnalyticsEntry e) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _AnalyticsDetailPage(entry: e),
        settings: const RouteSettings(name: '_debug_analytics_detail'),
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
          title: const Text('Аналитика'),
          actions: [
            ValueListenableBuilder<List<AnalyticsEntry>>(
              valueListenable: DebugBuffers.analytics,
              builder: (_, _, _) {
                final paused = DebugBuffers.analytics.paused;
                return IconButton(
                  tooltip: paused ? 'Продолжить' : 'Пауза',
                  icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                  onPressed: () =>
                      DebugBuffers.analytics.setPaused(paused: !paused),
                );
              },
            ),
            IconButton(
              tooltip: 'Очистить',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: DebugBuffers.analytics.clear,
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: TextField(
                controller: _searchCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Поиск: event / класс / screen / аналитика / data',
                  hintStyle: const TextStyle(color: Colors.white38),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: Colors.white38,
                    size: 18,
                  ),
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
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  FilterChip(
                    avatar: Icon(
                      Icons.shopping_cart_outlined,
                      size: 15,
                      color: _showECommerce ? Colors.black : _kEcom,
                    ),
                    label: const Text('e-commerce'),
                    labelStyle: TextStyle(
                      color: _showECommerce ? Colors.black : Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                    selected: _showECommerce,
                    showCheckmark: false,
                    onSelected: (v) => setState(() => _showECommerce = v),
                    selectedColor: _kEcom,
                    backgroundColor: _kCard,
                    side: const BorderSide(color: _kBorder),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: _kBorder),
            Expanded(
              child: ValueListenableBuilder<List<AnalyticsEntry>>(
                valueListenable: DebugBuffers.analytics,
                builder: (_, entries, _) {
                  final filtered = entries.reversed.where(_matches).toList();
                  if (filtered.isEmpty) {
                    return const Center(
                      child: Text(
                        'Событий нет',
                        style: TextStyle(color: Colors.white38),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (_, i) => _EventTile(
                      entry: filtered[i],
                      onTap: () => _openDetails(filtered[i]),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Карточка события в списке.
class _EventTile extends StatelessWidget {
  final AnalyticsEntry entry;
  final VoidCallback onTap;

  const _EventTile({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final accent = entry.isECommerce ? _kEcom : _kRegular;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: _kCard,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Цветной акцент слева.
                Container(width: 3, color: accent),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                entry.eventName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (entry.isECommerce) ...[
                              const SizedBox(width: 6),
                              const _Badge(text: 'e-com', color: _kEcom),
                            ],
                            const SizedBox(width: 8),
                            Text(
                              _formatTime(entry.time),
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 11,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          entry.eventClass,
                          style: TextStyle(
                            color: accent.withValues(alpha: 0.85),
                            fontSize: 11,
                            fontFamily: 'monospace',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (entry.screen != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                Icons.smartphone,
                                size: 12,
                                color: Colors.white38,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  entry.screen!,
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (entry.data.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            _previewData(entry.data),
                            style: const TextStyle(
                              color: Colors.white38,
                              fontSize: 11,
                              fontFamily: 'monospace',
                              height: 1.35,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: 6),
                        _Destinations(destinations: entry.destinations),
                      ],
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(right: 6),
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

class _Badge extends StatelessWidget {
  final String text;
  final Color color;

  const _Badge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Пилюли аналитик, в которые ушло событие. Если ни в одну — явная пометка.
class _Destinations extends StatelessWidget {
  final List<String> destinations;

  const _Destinations({required this.destinations});

  @override
  Widget build(BuildContext context) {
    if (destinations.isEmpty) {
      return Row(
        children: [
          const Icon(Icons.block, size: 12, color: Colors.white24),
          const SizedBox(width: 4),
          Text(
            'не отправлено',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.35),
              fontSize: 10,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      );
    }
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: [
        for (final d in destinations)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xff20303A),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xff2E4A57)),
            ),
            child: Text(
              d,
              style: const TextStyle(
                color: Color(0xff7FD1E8),
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}

class _AnalyticsDetailPage extends StatelessWidget {
  final AnalyticsEntry entry;
  const _AnalyticsDetailPage({required this.entry});

  String get _prettyData {
    try {
      return const JsonEncoder.withIndent('  ').convert(entry.data);
    } on Object catch (_) {
      return entry.data.toString();
    }
  }

  Future<void> _copy(BuildContext context) async {
    final dest = entry.destinations.isEmpty
        ? 'не отправлено'
        : entry.destinations.join(', ');
    final txt =
        '${entry.eventName} (${entry.eventClass}) '
        '@ ${entry.time.toIso8601String()}\n'
        '${entry.screen == null ? '' : 'screen: ${entry.screen}\n'}'
        'отправлено в: $dest\n'
        'data:\n$_prettyData';
    await Clipboard.setData(ClipboardData(text: txt));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Событие скопировано'),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.all(12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = entry.isECommerce ? _kEcom : _kRegular;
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
          title: Text(entry.eventName, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: 'Скопировать всё',
              icon: const Icon(Icons.copy),
              onPressed: () => _copy(context),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            // Заголовок: фактическое имя + бейдж e-commerce.
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SelectableText(
                    entry.eventName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (entry.isECommerce)
                  const _Badge(text: 'e-com', color: _kEcom),
              ],
            ),
            const SizedBox(height: 14),
            _MetaCard(
              rows: [
                _MetaRow('Класс', entry.eventClass, mono: true),
                _MetaRow('Время', entry.time.toIso8601String()),
                if (entry.screen != null) _MetaRow('Screen', entry.screen!),
                _MetaRow('e-commerce', entry.isECommerce ? 'да' : 'нет'),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text(
                  'ОТПРАВЛЕНО В',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${entry.destinations.length}',
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _Destinations(destinations: entry.destinations),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text(
                  'ПАРАМЕТРЫ',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${entry.data.length}',
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
                const Spacer(),
                if (entry.data.isNotEmpty)
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: _prettyData));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Параметры скопированы'),
                          behavior: SnackBarBehavior.floating,
                          margin: EdgeInsets.all(12),
                        ),
                      );
                    },
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.copy, size: 15, color: Colors.white54),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _kCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kBorder),
              ),
              child: entry.data.isEmpty
                  ? const Text(
                      'Без параметров',
                      style: TextStyle(color: Colors.white38, fontSize: 12),
                    )
                  : JsonTreeView(data: entry.data, initialExpandDepth: 3),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaRow {
  final String key;
  final String value;
  final bool mono;
  const _MetaRow(this.key, this.value, {this.mono = false});
}

class _MetaCard extends StatelessWidget {
  final List<_MetaRow> rows;
  const _MetaCard({required this.rows});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _kBorder),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: _kBorder),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 96,
                    child: Text(
                      rows[i].key,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Expanded(
                    child: SelectableText(
                      rows[i].value,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontFamily: rows[i].mono ? 'monospace' : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Компактное превью параметров для строки списка: `key: value` через ·.
String _previewData(Map<String, dynamic> data) {
  return data.entries.map((e) => '${e.key}: ${e.value}').join('  ·  ');
}

String _formatTime(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}
