import 'package:debug_panel/src/infrastructure/debug_buffers.dart';
import 'package:debug_panel/src/sections/network_inspector_page.dart';
import 'package:debug_panel/src/sections/network_style.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:flutter/material.dart';

class NetworkSection extends StatelessWidget {
  const NetworkSection({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<NetworkEntry>>(
      valueListenable: DebugBuffers.network,
      builder: (_, entries, _) {
        final errorCount = entries.where((e) => e.isError).length;
        final recent = entries.reversed.take(15).toList();

        return DebugSection(
          title: 'Сеть (${entries.length})',
          icon: Icons.cloud_sync_outlined,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Счётчик ошибок — тем же цветом, что 5xx/сетевые ошибки
              // в инспекторе.
              if (errorCount > 0) ...[
                DebugBadge(
                  'ошибок: $errorCount',
                  color: netStatusStyle(NetStatusGroup.serverError).color,
                ),
                const SizedBox(width: 4),
              ],
              IconButton(
                tooltip: 'Очистить',
                icon: const Icon(
                  Icons.delete_sweep_outlined,
                  color: Colors.white70,
                  size: 18,
                ),
                onPressed: DebugBuffers.network.clear,
              ),
              IconButton(
                tooltip: 'Открыть инспектор',
                icon: const Icon(
                  Icons.open_in_new,
                  color: Colors.white70,
                  size: 18,
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const NetworkInspectorPage(),
                    settings: const RouteSettings(name: '_debug_network'),
                  ),
                ),
              ),
            ],
          ),
          children: [
            if (recent.isEmpty)
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Запросов пока нет',
                  style: TextStyle(color: Colors.white54),
                ),
              )
            else
              ...recent.map(
                (e) => InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const NetworkInspectorPage(),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            vertical: 3,
                            horizontal: 4,
                          ),
                          decoration: BoxDecoration(
                            color: networkStatusColor(
                              e,
                            ).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            networkStatusLabel(e),
                            style: TextStyle(
                              color: networkStatusColor(e),
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 46,
                          child: Text(
                            e.method.toUpperCase(),
                            style: TextStyle(
                              color: networkMethodColor(e.method),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                Uri.tryParse(e.url)?.path ?? e.url,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (e.label != null)
                                Text(
                                  e.label!,
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 10.5,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const Divider(height: 1),
            DebugActionTile(
              label: 'Открыть инспектор',
              icon: Icons.arrow_forward,
              subtitle: '${entries.length} запросов в буфере (≤ 100)',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const NetworkInspectorPage(),
                  settings: const RouteSettings(name: '_debug_network'),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
