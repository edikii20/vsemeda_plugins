import 'package:cached_network_image/cached_network_image.dart';
import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_storage/get_storage.dart';

class StorageSection extends StatefulWidget {
  const StorageSection({super.key});

  @override
  State<StorageSection> createState() => _StorageSectionState();
}

class _StorageSectionState extends State<StorageSection> {
  final _box = GetStorage();
  final _secure = const FlutterSecureStorage();
  Map<String, String> _secureSnapshot = {};
  bool _loadingSecure = false;

  @override
  void initState() {
    super.initState();
    _loadSecure();
  }

  Future<void> _loadSecure() async {
    if (_loadingSecure) return;
    setState(() => _loadingSecure = true);
    try {
      _secureSnapshot = await _secure.readAll();
    } on Object catch (_) {
      _secureSnapshot = {};
    }
    if (!mounted) return;
    setState(() => _loadingSecure = false);
  }

  String _preview(dynamic v) {
    if (v == null) return 'null';
    final s = v.toString();
    return s.length > 200 ? '${s.substring(0, 200)}…' : s;
  }

  Future<bool> _confirm(String title, String body) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xff1B1B1F),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        content: Text(body, style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Стереть',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    return r ?? false;
  }

  Future<void> _deleteKey(String key) async {
    if (!await _confirm('Удалить ключ?', key)) return;
    await _box.remove(key);
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _deleteSecureKey(String key) async {
    if (!await _confirm('Удалить secure-ключ?', key)) return;
    await _secure.delete(key: key);
    await _loadSecure();
  }

  Future<void> _clearImageCache() async {
    await CachedNetworkImage.evictFromCache('');
    await DefaultCacheManager().emptyCache();
    await DebugPanelGate.host?.clearImageCache?.call();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Кэш изображений очищен'),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.all(12),
      ),
    );
  }

  Future<void> _fullReset() async {
    if (!await _confirm(
      'Полный reset?',
      'Будет очищен GetStorage, secure storage и image cache. Состояние session будет потеряно.',
    )) {
      return;
    }
    await _box.erase();
    await _secure.deleteAll();
    await DefaultCacheManager().emptyCache();
    await DebugPanelGate.host?.clearImageCache?.call();
    await _loadSecure();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Storage очищен. Рекомендуется перезапуск'),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.all(12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keys = _box.getKeys<Iterable<dynamic>>().cast<String>().toList()
      ..sort();

    return Column(
      children: [
        DebugSection(
          title: 'GetStorage (${keys.length})',
          icon: Icons.storage,
          trailing: IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70, size: 18),
            onPressed: () => setState(() {}),
          ),
          children: [
            if (keys.isEmpty)
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text('Пусто', style: TextStyle(color: Colors.white54)),
              )
            else
              ...keys.map((k) {
                final value = _box.read<dynamic>(k);
                return DebugTile(
                  label: k,
                  value: _preview(value),
                  monospace: true,
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: Colors.redAccent,
                    ),
                    onPressed: () => _deleteKey(k),
                  ),
                  onTap: () async {
                    await Clipboard.setData(
                      ClipboardData(text: value?.toString() ?? ''),
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Скопировано: $k'),
                        duration: const Duration(milliseconds: 1200),
                        behavior: SnackBarBehavior.floating,
                        margin: const EdgeInsets.all(12),
                      ),
                    );
                  },
                );
              }),
          ],
        ),
        DebugSection(
          title: 'Secure Storage (${_secureSnapshot.length})',
          icon: Icons.lock_outline,
          trailing: IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70, size: 18),
            onPressed: _loadSecure,
          ),
          children: [
            if (_loadingSecure)
              const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else if (_secureSnapshot.isEmpty)
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text('Пусто', style: TextStyle(color: Colors.white54)),
              )
            else
              ..._secureSnapshot.entries.map((e) {
                return DebugTile(
                  label: e.key,
                  value: _preview(e.value),
                  monospace: true,
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: Colors.redAccent,
                    ),
                    onPressed: () => _deleteSecureKey(e.key),
                  ),
                );
              }),
          ],
        ),
        DebugSection(
          title: 'Quick clears',
          icon: Icons.cleaning_services_outlined,
          children: [
            DebugActionTile(
              label: 'Clear image cache',
              subtitle: 'CachedNetworkImage + DefaultCacheManager',
              icon: Icons.image_not_supported,
              onTap: _clearImageCache,
            ),
            DebugActionTile(
              label: 'Erase GetStorage',
              subtitle: 'Все ключи будут удалены',
              icon: Icons.delete_sweep_outlined,
              color: Colors.orangeAccent,
              onTap: () async {
                if (!await _confirm(
                  'Erase GetStorage?',
                  'Все ${_box.getKeys<Iterable<dynamic>>().length} ключей будут удалены.',
                )) {
                  return;
                }
                await _box.erase();
                if (!mounted) return;
                setState(() {});
              },
            ),
            DebugActionTile(
              label: 'Full reset',
              subtitle: 'GetStorage + Secure Storage + Image cache',
              icon: Icons.dangerous_outlined,
              color: Colors.redAccent,
              onTap: _fullReset,
            ),
          ],
        ),
      ],
    );
  }
}
