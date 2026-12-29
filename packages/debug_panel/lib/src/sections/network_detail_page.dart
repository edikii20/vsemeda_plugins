import 'dart:convert';
import 'dart:io';

import 'package:debug_panel/src/infrastructure/debug_buffers.dart';
import 'package:debug_panel/src/sections/network_style.dart';
import 'package:debug_panel/src/widgets/json_tree_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class NetworkDetailPage extends StatelessWidget {
  final NetworkEntry entry;
  const NetworkDetailPage({required this.entry, super.key});

  String _prettyJson(dynamic data) {
    if (data == null) return '—';
    if (data is String) {
      try {
        final parsed = jsonDecode(data);
        return const JsonEncoder.withIndent('  ').convert(parsed);
      } on Object catch (_) {
        return data;
      }
    }
    try {
      return const JsonEncoder.withIndent('  ').convert(data);
    } on Object catch (_) {
      return data.toString();
    }
  }

  /// true, если значение похоже на JSON-объект/массив и его стоит
  /// показывать деревом, а не плоским текстом.
  bool _isJsonLike(dynamic data) {
    final decoded = decodeJsonLike(data);
    return decoded is Map || decoded is List;
  }

  String _formatHeaders(Map<String, dynamic>? headers) {
    if (headers == null || headers.isEmpty) return '—';
    return headers.entries.map((e) => '${e.key}: ${e.value}').join('\n');
  }

  String _formatQuery() {
    if (entry.queryParams == null || entry.queryParams!.isEmpty) return '—';
    return entry.queryParams!.entries
        .map((e) => '${e.key}: ${e.value}')
        .join('\n');
  }

  String _asCurl() {
    final b = StringBuffer('curl -X ${entry.method} ');
    entry.requestHeaders.forEach((k, v) {
      b.write("-H '$k: $v' ");
    });
    final body = entry.requestBody;
    if (body != null) {
      final bodyStr = body is String ? body : jsonEncode(body);
      b.write("-d '${bodyStr.replaceAll("'", r"\'")}' ");
    }
    var fullUrl = entry.url;
    if (entry.queryParams != null && entry.queryParams!.isNotEmpty) {
      final q = entry.queryParams!.entries
          .map(
            (e) =>
                '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value.toString())}',
          )
          .join('&');
      fullUrl = fullUrl.contains('?') ? '$fullUrl&$q' : '$fullUrl?$q';
    }
    b.write("'$fullUrl'");
    return b.toString();
  }

  /// Текстовый отчёт по блокам — ровно так, как запрос выглядит на экране.
  String _buildBlocksReport() {
    final b = StringBuffer();
    final st =
        entry.statusCode?.toString() ??
        (entry.errorMessage != null ? 'ERR' : '…');
    b
      ..writeln('=== NETWORK REQUEST ===')
      ..writeln(
        '${entry.method} $st · ${entry.duration?.inMilliseconds ?? '—'} ms',
      )
      ..writeln();

    void block(String title, String content) {
      b
        ..writeln(title.toUpperCase())
        ..writeln(content)
        ..writeln();
    }

    block('URL', [entry.url, if (entry.label != null) entry.label!].join('\n'));
    if (entry.fault != null) block('Подмена из дебаг-панели', entry.fault!);
    block(
      'Время',
      '${entry.startedAt.toIso8601String()}\n'
          'Длительность: ${entry.duration?.inMilliseconds ?? '—'} мс',
    );
    if (entry.errorMessage != null) {
      block('Ошибка (${entry.errorType ?? 'неизвестно'})', entry.errorMessage!);
    }
    block('Параметры', _formatQuery());
    block('Заголовки запроса', _formatHeaders(entry.requestHeaders));
    block('Тело запроса', _prettyJson(entry.requestBody));
    block('Заголовки ответа', _formatHeaders(entry.responseHeaders));
    block('Тело ответа', _prettyJson(entry.responseBody));

    b.writeln('=== END ===');
    return b.toString();
  }

  /// Структурированное представление для экспорта в .json.
  Map<String, dynamic> _asJsonMap() => {
    if (entry.label != null) 'label': entry.label,
    'method': entry.method,
    'url': entry.url,
    'statusCode': entry.statusCode,
    'statusMessage': entry.statusMessage,
    'startedAt': entry.startedAt.toIso8601String(),
    'durationMs': entry.duration?.inMilliseconds,
    'queryParams': entry.queryParams,
    'requestHeaders': entry.requestHeaders,
    'requestBody': decodeJsonLike(entry.requestBody),
    'responseHeaders': entry.responseHeaders,
    'responseBody': decodeJsonLike(entry.responseBody),
    if (entry.errorMessage != null)
      'error': {'type': entry.errorType, 'message': entry.errorMessage},
  };

  String _fileBaseName() {
    final path = Uri.tryParse(entry.url)?.path ?? '';
    final slug = path
        .replaceAll(RegExp('[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final ts = entry.startedAt
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final parts = ['network', entry.method, if (slug.isNotEmpty) slug, ts];
    return parts.join('_');
  }

  Future<void> _shareFile(
    BuildContext context, {
    required String extension,
    required String content,
    required String mimeType,
  }) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${_fileBaseName()}.$extension');
      await file.writeAsString(content);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: mimeType)],
          subject:
              '${entry.method} ${entry.statusCode ?? ''} ${Uri.tryParse(entry.url)?.path ?? entry.url}',
        ),
      );
    } on Object catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ошибка экспорта: $e'),
          duration: const Duration(milliseconds: 1800),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(12),
        ),
      );
    }
  }

  Color get _statusColor => networkStatusColor(entry);

  Future<void> _copy(BuildContext context, String label, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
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
    final reqBody = _prettyJson(entry.requestBody);
    final resBody = _prettyJson(entry.responseBody);
    final reqHeaders = _formatHeaders(entry.requestHeaders);
    final resHeaders = _formatHeaders(entry.responseHeaders);
    final query = _formatQuery();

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
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _statusColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  networkStatusLabel(entry),
                  style: TextStyle(
                    color: _statusColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                entry.method.toUpperCase(),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: networkMethodColor(entry.method),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Скопировать как cURL',
              icon: const Icon(Icons.terminal),
              onPressed: () => _copy(context, 'cURL', _asCurl()),
            ),
            PopupMenuButton<String>(
              tooltip: 'Экспорт в файл',
              icon: const Icon(Icons.ios_share),
              color: kNetCard,
              onSelected: (value) {
                switch (value) {
                  case 'txt':
                    _shareFile(
                      context,
                      extension: 'txt',
                      content: _buildBlocksReport(),
                      mimeType: 'text/plain',
                    );
                  case 'json':
                    _shareFile(
                      context,
                      extension: 'json',
                      content: const JsonEncoder.withIndent(
                        '  ',
                      ).convert(_asJsonMap()),
                      mimeType: 'application/json',
                    );
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'txt',
                  child: Text(
                    'Файл по блокам (.txt)',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
                PopupMenuItem(
                  value: 'json',
                  child: Text(
                    'Файл JSON (.json)',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
              ],
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _Block(
              title: 'URL',
              content: entry.url,
              caption: entry.label,
              onCopy: () => _copy(context, 'URL', entry.url),
            ),
            _Block(
              title: 'Время',
              content:
                  '${entry.startedAt.toIso8601String()}\nДлительность: ${entry.duration?.inMilliseconds ?? '—'} мс',
              // Медленный запрос помечаем тем же цветом, что и в списке.
              color: (entry.duration?.inMilliseconds ?? 0) >= kNetSlowMs
                  ? kNetSlowColor
                  : null,
            ),
            if (entry.fault != null)
              _Block(
                title: 'Подмена из дебаг-панели',
                content: entry.fault!,
                color: Colors.orangeAccent,
              ),
            if (entry.errorMessage != null)
              _Block(
                title: 'Ошибка (${entry.errorType ?? 'неизвестно'})',
                content: entry.errorMessage!,
                color: _statusColor,
                onCopy: () => _copy(context, 'Ошибка', entry.errorMessage!),
              ),
            _Block(
              title: 'Параметры',
              content: query,
              onCopy: query == '—'
                  ? null
                  : () => _copy(context, 'Параметры', query),
            ),
            _Block(
              title: 'Заголовки запроса',
              content: reqHeaders,
              onCopy: () => _copy(context, 'Заголовки запроса', reqHeaders),
            ),
            _Block(
              title: 'Тело запроса',
              content: reqBody,
              json: _isJsonLike(entry.requestBody) ? entry.requestBody : null,
              onCopy: reqBody == '—'
                  ? null
                  : () => _copy(context, 'Тело запроса', reqBody),
            ),
            _Block(
              title: 'Заголовки ответа',
              content: resHeaders,
              onCopy: resHeaders == '—'
                  ? null
                  : () => _copy(context, 'Заголовки ответа', resHeaders),
            ),
            _Block(
              title: 'Тело ответа',
              content: resBody,
              json: _isJsonLike(entry.responseBody) ? entry.responseBody : null,
              onCopy: resBody == '—'
                  ? null
                  : () => _copy(context, 'Тело ответа', resBody),
            ),
          ],
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  final String title;
  final String content;
  final String? caption;
  final VoidCallback? onCopy;
  final Color? color;

  /// Если задано — тело показывается коллапсируемым JSON-деревом
  /// вместо плоского [content].
  final dynamic json;

  const _Block({
    required this.title,
    required this.content,
    this.caption,
    this.onCopy,
    this.color,
    this.json,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: kNetCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kNetBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title.toUpperCase(),
                    style: TextStyle(
                      color: color ?? Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                if (onCopy != null)
                  IconButton(
                    iconSize: 16,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: const Icon(Icons.copy, color: Colors.white54),
                    onPressed: onCopy,
                  ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(12, 0, 12, caption == null ? 10 : 4),
            child: json != null
                ? JsonTreeView(data: json)
                : SelectableText(
                    content,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontFamily: 'monospace',
                      height: 1.4,
                    ),
                  ),
          ),
          if (caption != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: SelectableText(
                caption!,
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
