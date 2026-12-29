import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:flutter/material.dart';

/// Экран со списком переопределяемых ключей одного источника
/// ([DebugOverridesController]) — поиск, просмотр значения/дефолта, правка и
/// сброс оверрайда. Переиспользуется для Remote Config и App Settings.
class OverridesPage extends StatefulWidget {
  final String title;
  final DebugOverridesController controller;

  const OverridesPage({
    required this.title,
    required this.controller,
    super.key,
  });

  @override
  State<OverridesPage> createState() => _OverridesPageState();
}

class _OverridesPageState extends State<OverridesPage> {
  bool _refreshing = false;
  String _query = '';

  DebugOverridesController get _c => widget.controller;
  bool get _canOverride => _c.supportsOverrides;

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      await _c.refresh();
    } on Object catch (_) {}
    if (!mounted) return;
    setState(() => _refreshing = false);
  }

  Future<void> _clearAll() async {
    if (!_canOverride) return;
    await _c.clearAll();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _edit(DebugOverrideEntry entry) async {
    if (!_canOverride) return;
    final ctrl = TextEditingController(text: entry.currentValue);

    final result = await showModalBottomSheet<_EditResult>(
      context: context,
      backgroundColor: const Color(0xff1B1B1F),
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: _Editor(
          controller: ctrl,
          key: ValueKey(entry.name),
          entry: entry,
        ),
      ),
    );
    ctrl.dispose();

    if (result == null) return;
    if (result.clear) {
      await _c.clearOverride(entry.name);
    } else if (result.value != null) {
      try {
        await _c.setOverride(entry.name, result.value!);
      } on Object catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Не получилось: $e'),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(12),
          ),
        );
        return;
      }
    }
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final entries = _c.entries;
    final filtered = _query.isEmpty
        ? entries
        : entries.where((e) => e.name.toLowerCase().contains(_query)).toList();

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
          title: Text(widget.title),
          actions: [
            IconButton(
              tooltip: 'Обновить с сервера',
              icon: _refreshing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_download_outlined),
              onPressed: _refreshing ? null : _refresh,
            ),
            if (_canOverride)
              IconButton(
                tooltip: 'Clear all overrides',
                icon: const Icon(Icons.layers_clear),
                onPressed: _clearAll,
              ),
          ],
        ),
        body: Column(
          children: [
            if (!_canOverride)
              Container(
                width: double.infinity,
                color: Colors.orangeAccent.withValues(alpha: 0.15),
                padding: const EdgeInsets.all(12),
                child: const Text(
                  'Оверрайды не подключены (только просмотр).',
                  style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: TextField(
                style: const TextStyle(color: Colors.white, fontSize: 13),
                onChanged: (v) => setState(() => _query = v.toLowerCase()),
                decoration: const InputDecoration(
                  hintText: 'Поиск по ключу',
                  hintStyle: TextStyle(color: Colors.white38),
                  prefixIcon: Icon(
                    Icons.search,
                    color: Colors.white38,
                    size: 18,
                  ),
                  isDense: true,
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xff3A3A40)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.white54),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, color: Color(0xff1B1B1F)),
                itemBuilder: (_, i) {
                  final entry = filtered[i];
                  final overridden = entry.isOverridden;
                  return InkWell(
                    onTap: _canOverride ? () => _edit(entry) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        entry.name,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontFamily: 'monospace',
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (overridden)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.orangeAccent.withValues(
                                            alpha: 0.25,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            3,
                                          ),
                                        ),
                                        child: const Text(
                                          'override',
                                          style: TextStyle(
                                            color: Colors.orangeAccent,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  entry.typeLabel,
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 10,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'value: ${entry.currentValue}',
                                  style: TextStyle(
                                    color: overridden
                                        ? Colors.orangeAccent
                                        : Colors.lightBlueAccent,
                                    fontSize: 12,
                                    fontFamily: 'monospace',
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'default: ${entry.defaultValue}',
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 11,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (overridden)
                            IconButton(
                              icon: const Icon(
                                Icons.close,
                                size: 18,
                                color: Colors.redAccent,
                              ),
                              tooltip: 'Clear override',
                              onPressed: () async {
                                await _c.clearOverride(entry.name);
                                if (!mounted) return;
                                setState(() {});
                              },
                            )
                          else if (_canOverride)
                            const Icon(
                              Icons.edit,
                              size: 16,
                              color: Colors.white38,
                            ),
                        ],
                      ),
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

class _EditResult {
  final String? value;
  final bool clear;
  const _EditResult({this.value, this.clear = false});
}

class _Editor extends StatefulWidget {
  final TextEditingController controller;
  final DebugOverrideEntry entry;
  const _Editor({required this.controller, required this.entry, super.key});

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late bool _boolValue;
  late String _selectedValue;

  @override
  void initState() {
    super.initState();
    _boolValue = widget.controller.text.toLowerCase() == 'true';
    _selectedValue = widget.controller.text;
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final options = entry.allowedValues;
    final hasOptions = options != null && options.isNotEmpty;
    final isBool = entry.type == DebugOverrideType.boolean;
    final isNumber =
        entry.type == DebugOverrideType.number ||
        entry.type == DebugOverrideType.nullableNumber;
    final isNullable = entry.type == DebugOverrideType.nullableNumber;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          entry.name,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFamily: 'monospace',
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'default: ${entry.defaultValue}',
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
        const SizedBox(height: 16),
        if (hasOptions)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in options)
                ChoiceChip(
                  label: Text(option),
                  selected: _selectedValue == option,
                  labelStyle: TextStyle(
                    color: _selectedValue == option
                        ? Colors.black
                        : Colors.white70,
                    fontFamily: 'monospace',
                    fontSize: 13,
                  ),
                  backgroundColor: const Color(0xff2A2A30),
                  selectedColor: Colors.lightBlueAccent,
                  onSelected: (_) => setState(() {
                    _selectedValue = option;
                    widget.controller.text = option;
                  }),
                ),
            ],
          )
        else if (isBool)
          Row(
            children: [
              const Text('Значение:', style: TextStyle(color: Colors.white70)),
              const Spacer(),
              Switch(
                value: _boolValue,
                onChanged: (v) => setState(() {
                  _boolValue = v;
                  widget.controller.text = v.toString();
                }),
              ),
            ],
          )
        else
          TextField(
            controller: widget.controller,
            autofocus: true,
            keyboardType: isNumber ? TextInputType.number : TextInputType.text,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: isNullable ? "число или 'null'" : 'value',
              hintStyle: const TextStyle(color: Colors.white38),
              enabledBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: Color(0xff3A3A40)),
              ),
              focusedBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: Colors.white54),
              ),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, const _EditResult(clear: true)),
              child: const Text(
                'Сбросить',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Отмена'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(
                context,
                _EditResult(value: widget.controller.text),
              ),
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ],
    );
  }
}
