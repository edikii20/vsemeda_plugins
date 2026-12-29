import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Унифицированный list-tile для debug-меню: label сверху, value снизу,
/// тап = копирование значения в буфер. trailing — кастомный action (свитч,
/// иконка и т.д.).
class DebugTile extends StatelessWidget {
  final String label;
  final String? value;
  final String? hint;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool monospace;
  final bool copyable;

  const DebugTile({
    required this.label,
    super.key,
    this.value,
    this.hint,
    this.trailing,
    this.onTap,
    this.monospace = false,
    this.copyable = true,
  });

  Future<void> _handleTap(BuildContext context) async {
    if (onTap != null) {
      onTap!();
      return;
    }
    final v = value;
    if (!copyable || v == null || v.isEmpty || v == '—') return;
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
    final v = value ?? '—';
    final isEmpty = v == '—';
    final showCopy = trailing == null && copyable && !isEmpty && onTap == null;
    return InkWell(
      onTap: () => _handleTap(context),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Подпись — фиксированная колонка слева, значения выравниваются.
            SizedBox(
              width: 108,
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                    height: 1.25,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(
                    v,
                    style: TextStyle(
                      color: isEmpty ? Colors.white38 : Colors.white,
                      fontSize: 13,
                      fontFamily: monospace ? 'monospace' : null,
                      height: 1.3,
                    ),
                    maxLines: 3,
                  ),
                  if (hint != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      hint!,
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 10),
              Padding(padding: const EdgeInsets.only(top: 1), child: trailing),
            ] else if (showCopy) ...[
              const SizedBox(width: 10),
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.copy_outlined,
                  size: 13,
                  color: Colors.white24,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Тонкий разделитель между key/value-строками — для «табличного» вида
/// плотных списков (Инфо, Device, Screen).
class DebugTileDivider extends StatelessWidget {
  const DebugTileDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.only(left: 14),
      color: const Color(0x12FFFFFF),
    );
  }
}

/// Прокладывает [DebugTileDivider] между элементами списка.
List<Widget> withRowDividers(List<Widget> tiles) {
  final out = <Widget>[];
  for (var i = 0; i < tiles.length; i++) {
    if (i > 0) out.add(const DebugTileDivider());
    out.add(tiles[i]);
  }
  return out;
}

class DebugActionTile extends StatelessWidget {
  final String label;
  final String? subtitle;
  final IconData icon;
  final Color? color;
  final VoidCallback onTap;

  const DebugActionTile({
    required this.label,
    required this.icon,
    required this.onTap,
    super.key,
    this.subtitle,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? Colors.white;
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: c.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(icon, size: 15, color: c),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: c,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 16, color: Colors.white38),
          ],
        ),
      ),
    );
  }
}
