import 'dart:async';

import 'package:debug_panel/src/controller.dart';
import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/infrastructure/debug_buffers.dart';
import 'package:debug_panel/src/sections/analytics_page.dart';
import 'package:debug_panel/src/widgets/inspector_chip.dart';
import 'package:debug_panel/src/widgets/swipe_dismiss_wrapper.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

// Палитра тостов — тёмные полупрозрачные баблы в стиле FAB.
const _kBubbleBg = Color(0xF01A1A20);
const _kBubbleBorder = Color(0x33FFFFFF);
const _kEcom = Color(0xff34D399);
const _kRegular = Color(0xffA48BFF);

/// Время жизни одного бабла.
const _kToastTtl = Duration(seconds: 5);

/// Максимум одновременно живущих тостов (защита от бёрстов).
const _kMaxToasts = 30;

/// Realtime-тосты поверх приложения стопкой (как пуши): отправленные
/// аналитические события (тумблер в секции «Аналитика») и события
/// инспекторов хоста (тумблер на вкладке инспектора).
///
/// • новый бабл живёт [_kToastTtl] и сам исчезает;
/// • свайп по стопке убирает её целиком;
/// • тап по конкретному баблу открывает детальную карточку события или
///   вкладку инспектора;
/// • тап по свёрнутой стопке раскрывает её; из раскрытой можно свернуть обратно.
class RealtimeToastsOverlay extends StatefulWidget {
  const RealtimeToastsOverlay({super.key});

  @override
  State<RealtimeToastsOverlay> createState() => _RealtimeToastsOverlayState();
}

class _Toast {
  final int id;
  final AnalyticsEntry? entry;
  final DebugInspector? inspector;
  final DebugInspectorBlock? block;

  const _Toast.analytics(this.id, AnalyticsEntry this.entry)
    : inspector = null,
      block = null;

  const _Toast.inspector(
    this.id,
    DebugInspector this.inspector,
    DebugInspectorBlock this.block,
  ) : entry = null;
}

class _RealtimeToastsOverlayState extends State<RealtimeToastsOverlay> {
  final List<_Toast> _items = [];
  final Map<int, Timer> _timers = {};
  int _seq = 0;
  bool _expanded = false;

  StreamSubscription<AnalyticsEntry>? _sub;
  final _inspectorSubs = <StreamSubscription<DebugInspectorBlock>>[];
  Worker? _toggleWorker;
  Worker? _inspectorsToggleWorker;
  DebugPanelController? _ctrl;

  @override
  void initState() {
    super.initState();
    _sub = DebugBuffers.analyticsStream.listen(_onEvent);
    final inspectors =
        DebugPanelGate.host?.inspectors ?? const <DebugInspector>[];
    for (final inspector in inspectors) {
      final events = inspector.events;
      if (events == null) continue;
      _inspectorSubs.add(
        events.listen((block) => _onInspectorEvent(inspector, block)),
      );
    }
    if (Get.isRegistered<DebugPanelController>()) {
      _ctrl = Get.find<DebugPanelController>();
      // Выключили тумблер — мгновенно убираем всю стопку.
      _toggleWorker = ever<bool>(_ctrl!.showRealtimeAnalytics, (on) {
        if (!on) _removeWhere((t) => t.entry != null);
      });
      _inspectorsToggleWorker = ever<Set<String>>(
        _ctrl!.realtimeInspectors,
        (titles) => _removeWhere(
          (t) => t.inspector != null && !titles.contains(t.inspector!.title),
        ),
      );
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    for (final sub in _inspectorSubs) {
      sub.cancel();
    }
    _toggleWorker?.dispose();
    _inspectorsToggleWorker?.dispose();
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    super.dispose();
  }

  void _onEvent(AnalyticsEntry e) {
    final ctrl = _ctrl;
    if (ctrl == null || !ctrl.showRealtimeAnalytics.value) return;
    _push(_Toast.analytics(_seq++, e));
  }

  void _onInspectorEvent(DebugInspector inspector, DebugInspectorBlock block) {
    final ctrl = _ctrl;
    if (ctrl == null || !ctrl.realtimeInspectors.contains(inspector.title)) {
      return;
    }
    _push(_Toast.inspector(_seq++, inspector, block));
  }

  void _push(_Toast toast) {
    if (!mounted) return;
    final id = toast.id;
    setState(() {
      _items.insert(0, toast);
      while (_items.length > _kMaxToasts) {
        final removed = _items.removeLast();
        _timers.remove(removed.id)?.cancel();
      }
    });
    // В раскрытой стопке баблы «заморожены» — авто-уход только в свёрнутой.
    if (!_expanded) _scheduleRemoval(id);
  }

  void _scheduleRemoval(int id) {
    _timers.remove(id)?.cancel();
    _timers[id] = Timer(_kToastTtl, () => _remove(id));
  }

  /// Раскрыть стопку: снимаем все таймеры, чтобы баблы не исчезали.
  void _expand() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    setState(() => _expanded = true);
  }

  /// Свернуть обратно: возвращаем авто-уход — свежие 5 сек каждому баблу.
  void _collapse() {
    setState(() => _expanded = false);
    for (final t in _items) {
      _scheduleRemoval(t.id);
    }
  }

  void _remove(int id) {
    _timers.remove(id)?.cancel();
    if (!mounted) return;
    setState(() {
      _items.removeWhere((t) => t.id == id);
      if (_items.isEmpty) _expanded = false;
    });
  }

  void _removeWhere(bool Function(_Toast toast) test) {
    for (final t in _items.where(test)) {
      _timers.remove(t.id)?.cancel();
    }
    if (!mounted) {
      _items.removeWhere(test);
      return;
    }
    setState(() {
      _items.removeWhere(test);
      if (_items.isEmpty) _expanded = false;
    });
  }

  void _dismissAll() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    if (!mounted) {
      _items.clear();
      return;
    }
    setState(() {
      _items.clear();
      _expanded = false;
    });
  }

  void _openDetail(_Toast toast) {
    _dismissAll();
    final entry = toast.entry;
    if (entry != null) {
      openAnalyticsEntryDetail(entry);
      return;
    }
    _ctrl?.openMenu(initialGroup: toast.inspector?.title);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _ctrl;
    if (ctrl == null) return const SizedBox.shrink();
    final media = MediaQuery.of(context);

    return Positioned(
      top: media.padding.top + 8,
      left: 8,
      right: 8,
      child: Obx(() {
        final hidden =
            (!ctrl.showRealtimeAnalytics.value &&
                ctrl.realtimeInspectors.isEmpty) ||
            ctrl.isMenuOpen.value ||
            _items.isEmpty;
        if (hidden) return const SizedBox.shrink();
        // Оверлей висит вне Scaffold — свой Material нужен, иначе IconButton/
        // InkWell внутри падают («No Material ancestor»).
        return Material(
          type: MaterialType.transparency,
          child: Align(
            alignment: Alignment.topCenter,
            // Свёрнутую стопку смахиваем вверх/влево/вправо — улетает целиком.
            // Раскрытую не оборачиваем свайпом: внутри вертикальный скролл,
            // а убрать её можно кнопками «свернуть»/«убрать все».
            child: _expanded
                ? _buildExpanded(media)
                : SwipeDismissWrapper(
                    onDismiss: _dismissAll,
                    child: _buildCollapsed(),
                  ),
          ),
        );
      }),
    );
  }

  // ── Свёрнутая стопка ─────────────────────────────────────────────
  Widget _buildCollapsed() {
    if (_items.length == 1) {
      final only = _items.first;
      return _Bubble(toast: only, onTap: () => _openDetail(only));
    }
    final visible = _items.take(3).toList();
    const peek = 9.0;
    return GestureDetector(
      onTap: _expand,
      behavior: HitTestBehavior.opaque,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          // Задние карточки рисуем первыми (глубже), верхнюю — последней.
          for (int i = visible.length - 1; i >= 0; i--)
            Padding(
              padding: EdgeInsets.only(top: i * peek),
              child: Transform.scale(
                scale: 1 - i * 0.045,
                alignment: Alignment.topCenter,
                child: IgnorePointer(
                  child: _Bubble(toast: visible[i], dimmed: i != 0),
                ),
              ),
            ),
          Positioned(
            top: -6,
            right: -2,
            child: _CountBadge(count: _items.length),
          ),
        ],
      ),
    );
  }

  // ── Раскрытая стопка ─────────────────────────────────────────────
  Widget _buildExpanded(MediaQueryData media) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
          decoration: BoxDecoration(
            color: _kBubbleBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _kBubbleBorder),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.analytics_outlined,
                size: 15,
                color: Colors.white70,
              ),
              const SizedBox(width: 8),
              Text(
                'События · ${_items.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              IconButton(
                iconSize: 18,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.unfold_less, color: Colors.white70),
                onPressed: _collapse,
              ),
              IconButton(
                iconSize: 18,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, color: Colors.white70),
                onPressed: _dismissAll,
              ),
            ],
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: media.size.height * 0.5),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final t in _items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _Bubble(toast: t, onTap: () => _openDetail(t)),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Один бабл-«пуш» с событием.
class _Bubble extends StatelessWidget {
  final _Toast toast;
  final VoidCallback? onTap;
  final bool dimmed;

  const _Bubble({required this.toast, this.onTap, this.dimmed = false});

  @override
  Widget build(BuildContext context) {
    final entry = toast.entry;
    final block = toast.block;
    final accent = entry != null
        ? (entry.isECommerce ? _kEcom : _kRegular)
        : inspectorToneColor(block?.tone ?? DebugInspectorTone.neutral);
    final title = entry?.eventName ?? block?.title ?? '';
    final time = entry != null ? _formatTime(entry.time) : block?.trailing;
    final subtitle = entry != null
        ? (entry.destinations.isEmpty
              ? 'не отправлено'
              : entry.destinations.join(' · '))
        : block?.subtitle;
    final chips = block?.chips ?? const <DebugInspectorChip>[];
    return Opacity(
      opacity: dimmed ? 0.5 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              color: _kBubbleBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _kBubbleBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (time != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              time,
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 11,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: accent.withValues(alpha: 0.9),
                            fontSize: 11,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      if (chips.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        InspectorChipWrap(chips: chips),
                      ],
                    ],
                  ),
                ),
                if (onTap != null)
                  const Padding(
                    padding: EdgeInsets.only(left: 4, top: 2),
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

class _CountBadge extends StatelessWidget {
  final int count;
  const _CountBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: _kRegular,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Text(
        '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

String _formatTime(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}
