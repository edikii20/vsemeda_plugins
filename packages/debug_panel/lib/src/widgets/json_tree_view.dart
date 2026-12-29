import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Пытается привести произвольное значение к JSON-совместимой структуре.
/// Строку, похожую на JSON, декодирует; всё остальное возвращает как есть.
dynamic decodeJsonLike(dynamic data) {
  if (data is String) {
    final s = data.trim();
    if (s.isNotEmpty &&
        (s.startsWith('{') || s.startsWith('[') || s.startsWith('"'))) {
      try {
        return jsonDecode(s);
      } on Object catch (_) {}
    }
    return data;
  }
  return data;
}

/// Цвета для подсветки JSON (в стиле тёмной темы редактора).
class _JsonColors {
  static const key = Color(0xff9CDCFE);
  static const string = Color(0xffCE9178);
  static const number = Color(0xffB5CEA8);
  static const keyword = Color(0xff569CD6); // bool / null
  static const punctuation = Colors.white54;
  static const summary = Colors.white38;
}

const _monoStyle = TextStyle(
  fontSize: 12,
  fontFamily: 'monospace',
  height: 1.45,
);

/// Красивый коллапсируемый просмотр JSON-структуры.
///
/// Принимает уже разобранное значение (Map/List/примитив) либо строку,
/// которую попытается декодировать. Если это не JSON — покажет как текст.
class JsonTreeView extends StatelessWidget {
  final dynamic data;

  /// До какой глубины узлы раскрыты изначально.
  final int initialExpandDepth;

  const JsonTreeView({
    required this.data,
    super.key,
    this.initialExpandDepth = 2,
  });

  @override
  Widget build(BuildContext context) {
    final decoded = decodeJsonLike(data);
    if (decoded is! Map && decoded is! List) {
      return SelectableText(
        decoded?.toString() ?? '—',
        style: _monoStyle.copyWith(color: Colors.white),
      );
    }
    return _JsonNode(
      keyName: null,
      value: decoded,
      depth: 0,
      initialExpandDepth: initialExpandDepth,
    );
  }
}

class _JsonNode extends StatefulWidget {
  final String? keyName;
  final dynamic value;
  final int depth;
  final int initialExpandDepth;

  const _JsonNode({
    required this.keyName,
    required this.value,
    required this.depth,
    required this.initialExpandDepth,
  });

  @override
  State<_JsonNode> createState() => _JsonNodeState();
}

class _JsonNodeState extends State<_JsonNode> {
  static const _indent = 14.0;

  late bool _expanded;

  bool get _isMap => widget.value is Map;
  bool get _isList => widget.value is List;
  bool get _isExpandable =>
      (_isMap && (widget.value as Map).isNotEmpty) ||
      (_isList && (widget.value as List).isNotEmpty);

  @override
  void initState() {
    super.initState();
    _expanded = widget.depth < widget.initialExpandDepth;
  }

  void _toggle() {
    if (_isExpandable) setState(() => _expanded = !_expanded);
  }

  void _toast(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 1000),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(12),
      ),
    );
  }

  Future<void> _copySubtree() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final text = const JsonEncoder.withIndent('  ').convert(widget.value);
    await Clipboard.setData(ClipboardData(text: text));
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Ветка скопирована'),
        duration: Duration(milliseconds: 1000),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.all(12),
      ),
    );
  }

  /// Кол-во дочерних элементов для превью свёрнутого контейнера.
  int get _childCount =>
      _isMap ? (widget.value as Map).length : (widget.value as List).length;

  String get _openBracket => _isMap ? '{' : '[';
  String get _closeBracket => _isMap ? '}' : ']';

  TextSpan _keySpan() {
    if (widget.keyName == null) return const TextSpan();
    return TextSpan(
      children: [
        TextSpan(
          text: '"${widget.keyName}"',
          style: _monoStyle.copyWith(color: _JsonColors.key),
        ),
        TextSpan(
          text: ': ',
          style: _monoStyle.copyWith(color: _JsonColors.punctuation),
        ),
      ],
    );
  }

  /// TextSpan для листового (не разворачиваемого) значения.
  TextSpan _leafSpan(dynamic v) {
    if (v == null) {
      return TextSpan(
        text: 'null',
        style: _monoStyle.copyWith(color: _JsonColors.keyword),
      );
    }
    if (v is num) {
      return TextSpan(
        text: '$v',
        style: _monoStyle.copyWith(color: _JsonColors.number),
      );
    }
    if (v is bool) {
      return TextSpan(
        text: '$v',
        style: _monoStyle.copyWith(color: _JsonColors.keyword),
      );
    }
    if (v is Map || v is List) {
      // пустой контейнер
      final empty = v is Map ? '{}' : '[]';
      return TextSpan(
        text: empty,
        style: _monoStyle.copyWith(color: _JsonColors.punctuation),
      );
    }
    return TextSpan(
      text: '"$v"',
      style: _monoStyle.copyWith(color: _JsonColors.string),
    );
  }

  @override
  Widget build(BuildContext context) {
    final indent = EdgeInsets.only(left: widget.depth * _indent);

    // Лист — ключ + значение в одну строку.
    if (!_isExpandable) {
      return Padding(
        padding: indent,
        child: GestureDetector(
          onLongPress: () async {
            await Clipboard.setData(
              ClipboardData(text: widget.value?.toString() ?? 'null'),
            );
            _toast('Значение скопировано');
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: Text.rich(
              TextSpan(children: [_keySpan(), _leafSpan(widget.value)]),
            ),
          ),
        ),
      );
    }

    // Разворачиваемый контейнер.
    final header = Padding(
      padding: indent,
      child: InkWell(
        onTap: _toggle,
        onLongPress: _copySubtree,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                _expanded
                    ? Icons.keyboard_arrow_down
                    : Icons.keyboard_arrow_right,
                size: 16,
                color: Colors.white54,
              ),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      _keySpan(),
                      TextSpan(
                        text: _openBracket,
                        style: _monoStyle.copyWith(
                          color: _JsonColors.punctuation,
                        ),
                      ),
                      if (!_expanded) ...[
                        TextSpan(
                          text: ' … ',
                          style: _monoStyle.copyWith(
                            color: _JsonColors.summary,
                          ),
                        ),
                        TextSpan(
                          text: _closeBracket,
                          style: _monoStyle.copyWith(
                            color: _JsonColors.punctuation,
                          ),
                        ),
                        TextSpan(
                          text: '  $_childCount',
                          style: _monoStyle.copyWith(
                            color: _JsonColors.summary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!_expanded) return header;

    final children = <Widget>[];
    if (_isMap) {
      final map = widget.value as Map;
      for (final entry in map.entries) {
        children.add(
          _JsonNode(
            keyName: entry.key.toString(),
            value: entry.value,
            depth: widget.depth + 1,
            initialExpandDepth: widget.initialExpandDepth,
          ),
        );
      }
    } else {
      final list = widget.value as List;
      for (var i = 0; i < list.length; i++) {
        children.add(
          _JsonNode(
            keyName: '$i',
            value: list[i],
            depth: widget.depth + 1,
            initialExpandDepth: widget.initialExpandDepth,
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        ...children,
        // Закрывающая скобка на своём уровне отступа.
        Padding(
          padding: EdgeInsets.only(left: widget.depth * _indent + 16),
          child: Text(
            _closeBracket,
            style: _monoStyle.copyWith(color: _JsonColors.punctuation),
          ),
        ),
      ],
    );
  }
}
