import 'package:flutter/material.dart';

/// Карточка-секция для дебаг-диалога. Стиль приближен к панелям
/// flutter_blackbox: тёмный фон, тонкая обводка, лёгкая тень, заголовок
/// с иконкой и опциональным трейлинг-блоком (бэйджи / IconButton).
///
/// Тап по заголовку сворачивает/разворачивает секцию (плавная
/// `SizeTransition` + вращающийся chevron). Состояние сохраняется в
/// статической мапе, чтобы при переключении табов в [DebugPanelDialog]
/// разворачивание не сбрасывалось.
class DebugSection extends StatefulWidget {
  final String title;
  final IconData? icon;
  final List<Widget> children;
  final Widget? trailing;
  final Color? accent;
  final bool initiallyExpanded;

  const DebugSection({
    required this.title,
    required this.children,
    super.key,
    this.icon,
    this.trailing,
    this.accent,
    this.initiallyExpanded = true,
  });

  @override
  State<DebugSection> createState() => _DebugSectionState();
}

class _DebugSectionState extends State<DebugSection>
    with SingleTickerProviderStateMixin {
  /// Кеш состояний свёрнутости по стабильному ключу (см. [_persistKey]).
  /// Живёт на всё время сессии — при пересоздании диалога/таба секции
  /// открываются в том же положении, в котором их оставил тестировщик.
  static final Map<String, bool> _persisted = {};

  late bool _expanded;
  late final AnimationController _ctrl;

  /// Берём префикс до первого `(` — у некоторых секций title динамический
  /// (`Network (12, err: 1)`), без обрезки persist-key бы менялся при
  /// каждом тике.
  String get _persistKey {
    final t = widget.title;
    final paren = t.indexOf('(');
    return paren > 0 ? t.substring(0, paren).trim() : t;
  }

  @override
  void initState() {
    super.initState();
    _expanded = _persisted[_persistKey] ?? widget.initiallyExpanded;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: _expanded ? 1.0 : 0.0,
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _expanded = !_expanded;
      _persisted[_persistKey] = _expanded;
    });
    if (_expanded) {
      _ctrl.forward();
    } else {
      _ctrl.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final accentColor = widget.accent ?? const Color(0xffA48BFF);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xff1B1B22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xff2D2D38)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: const Color(0xff2D2D38),
          textTheme: Theme.of(context).textTheme.apply(
            bodyColor: Colors.white,
            displayColor: Colors.white,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Header (tappable) ────────────────────────────────────
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _toggle,
                  splashFactory: NoSplash.splashFactory,
                  highlightColor: Colors.transparent,
                  hoverColor: Colors.transparent,
                  focusColor: Colors.transparent,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
                    child: Row(
                      children: [
                        if (widget.icon != null) ...[
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Icon(
                              widget.icon,
                              size: 14,
                              color: accentColor,
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Text(
                            widget.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                        if (widget.trailing != null) ...[
                          DefaultTextStyle.merge(
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white60,
                            ),
                            child: widget.trailing!,
                          ),
                          const SizedBox(width: 2),
                        ],
                        RotationTransition(
                          turns: Tween(begin: 0.0, end: 0.5).animate(
                            CurvedAnimation(
                              parent: _ctrl,
                              curve: Curves.easeInOut,
                            ),
                          ),
                          child: const Icon(
                            Icons.expand_more,
                            size: 20,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // ── Animated body ────────────────────────────────────────
              ClipRect(
                child: SizeTransition(
                  sizeFactor: CurvedAnimation(
                    parent: _ctrl,
                    curve: Curves.easeInOut,
                  ),
                  alignment: AlignmentDirectional.topStart,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        height: 1,
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        color: const Color(0xff2D2D38),
                      ),
                      ...widget.children,
                      const SizedBox(height: 2),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Маленький круглый индикатор-цифра (для счётчиков типа «Network (12)»).
class DebugBadge extends StatelessWidget {
  final String text;
  final Color? color;
  const DebugBadge(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Colors.white24;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: c == Colors.white24 ? Colors.white70 : c,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
