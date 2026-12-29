import 'dart:io';

import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/infrastructure/debug_buffers.dart';
import 'package:debug_panel/src/infrastructure/debug_navigator_observer.dart';
import 'package:debug_panel/src/infrastructure/debug_sensitive_keys.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_storage/get_storage.dart';
import 'package:share_plus/share_plus.dart';

/// Bottom-sheet с настройкой и тремя действиями для экспорта дебаг-отчёта.
/// Открывается через кнопку в AppBar диалога — см. [openExportReportSheet].
class ExportReportSheet extends StatefulWidget {
  const ExportReportSheet({super.key});

  @override
  State<ExportReportSheet> createState() => _ExportReportSheetState();
}

class _ExportReportSheetState extends State<ExportReportSheet> {
  bool _busy = false;

  bool _includeIdentity = false;
  bool _includeNetwork = true;
  bool _includeLogs = true;
  bool _includeAnalytics = true;
  bool _includeNavigation = true;
  bool _includeStorage = false;

  String _mask(String? v) {
    if (v == null || v.isEmpty) return '—';
    if (v.length <= 12) return '••••';
    return '${v.substring(0, 6)}…${v.substring(v.length - 4)}';
  }

  Future<String> _buildReport() async {
    final b = StringBuffer();
    final host = DebugPanelGate.host;
    final info = host?.appInfo;
    final env = host?.environment;
    final now = DateTime.now().toIso8601String();

    b
      ..writeln('=== DEBUG REPORT ===')
      ..writeln('generated: $now')
      ..writeln()
      ..writeln('--- App ---')
      ..writeln('brand: ${info?.brand ?? '?'}')
      ..writeln('env: ${DebugPanelGate.currentEnv}')
      ..writeln(
        'mode: ${kReleaseMode
            ? 'release'
            : kProfileMode
            ? 'profile'
            : 'debug'}',
      )
      ..writeln(
        'version: ${info?.appVersion ?? '?'}+${info?.buildNumber ?? '?'}',
      )
      ..writeln('bundle: ${info?.bundleId ?? '?'}')
      ..writeln('host: ${env?.currentHost ?? '?'}')
      ..writeln('host overridden: ${env?.isHostOverridden ?? false}')
      ..writeln()
      ..writeln('--- Device ---');
    try {
      if (Platform.isIOS) {
        final i = await DeviceInfoPlugin().iosInfo;
        b
          ..writeln('model: ${i.utsname.machine}')
          ..writeln('os: iOS ${i.systemVersion}')
          ..writeln('physical: ${i.isPhysicalDevice}');
      } else if (Platform.isAndroid) {
        final a = await DeviceInfoPlugin().androidInfo;
        b
          ..writeln('model: ${a.manufacturer} ${a.model}')
          ..writeln(
            'os: Android ${a.version.release} (SDK ${a.version.sdkInt})',
          )
          ..writeln('physical: ${a.isPhysicalDevice}');
      }
    } on Object catch (e) {
      b.writeln('device info error: $e');
    }
    b.writeln();

    if (_includeIdentity) {
      final identity = host?.identity;
      b.writeln('--- Identity ---');
      for (final f in identity?.fields ?? const <DebugField>[]) {
        final value = f.sensitive ? _mask(f.value) : (f.value ?? '—');
        b.writeln('${f.label}: $value');
      }
      b
        ..writeln('jwt: ${_mask(identity?.authToken)}')
        ..writeln();
    }

    if (_includeNetwork) {
      final net = DebugBuffers.network.value.reversed.take(20).toList();
      b.writeln('--- Network (last ${net.length}) ---');
      for (final e in net) {
        final st =
            e.statusCode?.toString() ?? (e.errorMessage != null ? 'ERR' : '…');
        final ms = e.duration?.inMilliseconds ?? '?';
        b.writeln(
          '[${st.padLeft(3)}] ${e.method.padRight(6)} ${ms}ms  ${e.url}',
        );
        if (e.label != null) {
          b.writeln('     ${e.label}');
        }
        if (e.errorMessage != null) {
          b.writeln('     err: ${e.errorMessage}');
        }
      }
      b.writeln();
    }

    if (_includeLogs) {
      final logs = DebugBuffers.logs.value.reversed.take(50).toList();
      b.writeln('--- Logs (last ${logs.length}) ---');
      for (final l in logs) {
        b
          ..writeln(
            '[${l.level.name.toUpperCase().padRight(7)}] ${l.time.toIso8601String()}',
          )
          ..writeln('  ${l.message.replaceAll('\n', '\n  ')}');
        if (l.stackTrace != null) {
          b.writeln(
            '  stack: ${l.stackTrace!.split('\n').take(3).join(' | ')}',
          );
        }
      }
      b.writeln();
    }

    if (_includeAnalytics) {
      final ev = DebugBuffers.analytics.value.reversed.take(30).toList();
      b.writeln('--- Analytics (last ${ev.length}) ---');
      for (final e in ev) {
        b.writeln(
          '${e.time.toIso8601String()}  ${e.eventName}${e.screen != null ? '  @${e.screen}' : ''}',
        );
        if (e.data.isNotEmpty) {
          b.writeln('  ${e.data}');
        }
      }
      b.writeln();
    }

    if (_includeNavigation) {
      final nav = DebugNavigatorObserver.history.value.reversed
          .take(15)
          .toList();
      b.writeln('--- Navigation (last ${nav.length}) ---');
      for (final n in nav) {
        b.writeln(
          '${n.time.toIso8601String()}  ${n.kind.name.padRight(8)} ${n.from ?? '—'} → ${n.to ?? '—'}',
        );
      }
      b.writeln();
    }

    if (_includeStorage) {
      b.writeln('--- Storage keys ---');
      final box = GetStorage();
      final keys = (box.getKeys() as Iterable).map((e) => e.toString()).toList()
        ..sort();
      for (final k in keys) {
        final v = isSensitiveStorageKey(k) ? '<masked>' : box.read<dynamic>(k);
        final preview = v?.toString() ?? 'null';
        final short = preview.length > 80
            ? '${preview.substring(0, 80)}…'
            : preview;
        b.writeln('$k: $short');
      }
      b.writeln();
    }

    b.writeln('=== END ===');
    return b.toString();
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final text = await _buildReport();
      final info = DebugPanelGate.host?.appInfo;
      final brand = info?.brand ?? 'app';
      final ver = info?.appVersion ?? '?';
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          subject:
              'Debug report · $brand v$ver · ${DateTime.now().toIso8601String()}',
        ),
      );
    } on Object catch (e) {
      _toast('Ошибка: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyToClipboard() async {
    setState(() => _busy = true);
    try {
      final text = await _buildReport();
      await Clipboard.setData(ClipboardData(text: text));
      _toast('Report скопирован (${text.length} chars)');
    } on Object catch (e) {
      _toast('Ошибка: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _preview() async {
    setState(() => _busy = true);
    final text = await _buildReport();
    if (!mounted) return;
    setState(() => _busy = false);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ReportPreviewPage(text: text),
        settings: const RouteSettings(name: '_debug_report_preview'),
      ),
    );
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        duration: const Duration(milliseconds: 1800),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(12),
      ),
    );
  }

  Widget _toggle(String label, bool value, ValueChanged<bool> onChange) {
    return SwitchListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 13),
      ),
      value: value,
      onChanged: onChange,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Drag handle ──────────────────────────────────────
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
              // ── Header ───────────────────────────────────────────
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    Icon(Icons.ios_share, size: 18, color: Color(0xffA48BFF)),
                    SizedBox(width: 10),
                    Text(
                      'Export / Share',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                color: const Color(0xff2D2D38),
              ),
              // ── Toggles ──────────────────────────────────────────
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Text(
                  'Включить в отчёт',
                  style: TextStyle(color: Colors.white60, fontSize: 11),
                ),
              ),
              _toggle(
                'Network (20 запросов)',
                _includeNetwork,
                (v) => setState(() => _includeNetwork = v),
              ),
              _toggle(
                'Logs (50 записей)',
                _includeLogs,
                (v) => setState(() => _includeLogs = v),
              ),
              _toggle(
                'Analytics (30 событий)',
                _includeAnalytics,
                (v) => setState(() => _includeAnalytics = v),
              ),
              _toggle(
                'Navigation (15)',
                _includeNavigation,
                (v) => setState(() => _includeNavigation = v),
              ),
              _toggle(
                'Identity (deviceId, jwt mask)',
                _includeIdentity,
                (v) => setState(() => _includeIdentity = v),
              ),
              _toggle(
                'Storage keys',
                _includeStorage,
                (v) => setState(() => _includeStorage = v),
              ),
              Container(
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                color: const Color(0xff2D2D38),
              ),
              // ── Actions ──────────────────────────────────────────
              DebugActionTile(
                label: 'Предпросмотр',
                subtitle: 'Открыть отчёт в новом экране',
                icon: Icons.preview,
                onTap: _busy ? () {} : _preview,
              ),
              DebugActionTile(
                label: 'Скопировать в буфер',
                subtitle: 'Можно вставить в Slack / Telegram',
                icon: Icons.copy_all,
                onTap: _busy ? () {} : _copyToClipboard,
              ),
              DebugActionTile(
                label: 'Поделиться',
                subtitle: 'Через системный share-sheet',
                icon: Icons.share,
                onTap: _busy ? () {} : _share,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// Открыть Export/Share как modal bottom sheet. Используется из AppBar
/// дебаг-диалога.
Future<void> openExportReportSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xff14141A),
    barrierColor: Colors.black54,
    isScrollControlled: true,
    showDragHandle: false,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const ExportReportSheet(),
  );
}

class _ReportPreviewPage extends StatelessWidget {
  final String text;
  const _ReportPreviewPage({required this.text});

  @override
  Widget build(BuildContext context) {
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
          title: Text('Отчёт · ${text.length} символов'),
          actions: [
            IconButton(
              icon: const Icon(Icons.copy),
              tooltip: 'Скопировать',
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Скопировано'),
                    behavior: SnackBarBehavior.floating,
                    margin: EdgeInsets.all(12),
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.share),
              onPressed: () =>
                  SharePlus.instance.share(ShareParams(text: text)),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: SelectableText(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontFamily: 'monospace',
              height: 1.3,
            ),
          ),
        ),
      ),
    );
  }
}
