import 'package:debug_panel/src/controller.dart';
import 'package:debug_panel/src/infrastructure/debug_buffers.dart';
import 'package:debug_panel/src/sections/analytics_page.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class AnalyticsSection extends StatelessWidget {
  const AnalyticsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<AnalyticsEntry>>(
      valueListenable: DebugBuffers.analytics,
      builder: (_, entries, _) {
        final recent = entries.reversed.take(15).toList();
        final ecomCount = entries.where((e) => e.isECommerce).length;

        return DebugSection(
          title:
              'Аналитика (${entries.length}${ecomCount > 0 ? ', ecom: $ecomCount' : ''})',
          icon: Icons.analytics_outlined,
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
                onPressed: DebugBuffers.analytics.clear,
              ),
              IconButton(
                tooltip: 'Открыть',
                icon: const Icon(
                  Icons.open_in_new,
                  color: Colors.white70,
                  size: 18,
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AnalyticsPage(),
                    settings: const RouteSettings(name: '_debug_analytics'),
                  ),
                ),
              ),
            ],
          ),
          children: [
            _realtimeToggle(),
            const Divider(height: 1),
            if (recent.isEmpty)
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Событий пока нет',
                  style: TextStyle(color: Colors.white54),
                ),
              )
            else
              ...recent.map(
                (e) => Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.eventName,
                          style: TextStyle(
                            color: e.isECommerce
                                ? Colors.greenAccent
                                : Colors.white,
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (e.screen != null)
                        Flexible(
                          child: Text(
                            e.screen!,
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
                ),
              ),
            const Divider(height: 1),
            DebugActionTile(
              label: 'Открыть стрим событий',
              icon: Icons.arrow_forward,
              subtitle: '${entries.length} событий (≤ 300)',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AnalyticsPage(),
                  settings: const RouteSettings(name: '_debug_analytics'),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Тумблер realtime-тостов событий поверх приложения.
  Widget _realtimeToggle() {
    if (!Get.isRegistered<DebugPanelController>()) {
      return const SizedBox.shrink();
    }
    final ctrl = Get.find<DebugPanelController>();
    return Obx(
      () => SwitchListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        secondary: const Icon(
          Icons.notifications_active_outlined,
          color: Colors.white70,
          size: 20,
        ),
        title: const Text(
          'Realtime-тосты',
          style: TextStyle(color: Colors.white, fontSize: 13),
        ),
        subtitle: const Text(
          'Показывать события пушами поверх приложения',
          style: TextStyle(color: Colors.white54, fontSize: 11),
        ),
        value: ctrl.showRealtimeAnalytics.value,
        onChanged: (_) => ctrl.toggleRealtimeAnalytics(),
      ),
    );
  }
}
