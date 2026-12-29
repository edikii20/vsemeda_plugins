import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jwt_decoder/jwt_decoder.dart';

class IdentitySection extends StatefulWidget {
  const IdentitySection({super.key});

  @override
  State<IdentitySection> createState() => _IdentitySectionState();
}

class _IdentitySectionState extends State<IdentitySection> {
  bool _tokenRevealed = false;

  String _mask(String? v) {
    if (v == null || v.isEmpty) return '—';
    if (_tokenRevealed) return v;
    if (v.length <= 12) return '••••';
    return '${v.substring(0, 6)}…${v.substring(v.length - 4)}';
  }

  String _jwtDecoded(String token) {
    if (token.isEmpty) return '—';
    try {
      final payload = JwtDecoder.decode(token);
      final exp = JwtDecoder.getExpirationDate(token);
      return 'exp: $exp\n$payload';
    } on Object catch (e) {
      return 'decode error: $e';
    }
  }

  DebugTile _fieldTile(DebugField f) {
    final masked = f.sensitive;
    final raw = f.value ?? '';
    return DebugTile(
      label: f.label,
      value: masked ? _mask(f.value) : (f.value ?? '—'),
      hint: masked && raw.isNotEmpty ? 'tap = copy full' : null,
      monospace: f.monospace,
      onTap: masked && raw.isNotEmpty
          ? () => _copyToClipboard(context, f.label, raw)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final identity = DebugPanelGate.host?.identity;
    final token = identity?.authToken ?? '';
    final pushToken = identity?.pushToken;
    final apnsToken = identity?.apnsToken;

    return DebugSection(
      title: 'Identity',
      icon: Icons.fingerprint,
      trailing: IconButton(
        tooltip: _tokenRevealed ? 'Скрыть токены' : 'Показать токены',
        icon: Icon(
          _tokenRevealed ? Icons.visibility_off : Icons.visibility,
          color: Colors.white70,
          size: 18,
        ),
        onPressed: () => setState(() => _tokenRevealed = !_tokenRevealed),
      ),
      children: [
        ...(identity?.fields ?? const <DebugField>[]).map(_fieldTile),
        if (token.isNotEmpty)
          DebugTile(
            label: 'Auth token (JWT)',
            value: _tokenRevealed ? token : _mask(token),
            hint: 'tap = copy full',
            monospace: true,
            onTap: () => _copyToClipboard(context, 'Token', token),
          ),
        if (token.isNotEmpty)
          DebugTile(
            label: 'JWT decoded',
            value: _jwtDecoded(token),
            copyable: false,
            monospace: true,
          ),
        if (pushToken != null)
          DebugTile(
            label: 'FCM push token',
            value: _mask(pushToken),
            hint: 'tap = copy full',
            monospace: true,
            onTap: () => _copyToClipboard(context, 'Push token', pushToken),
          ),
        if (apnsToken != null)
          DebugTile(
            label: 'APNS token',
            value: _mask(apnsToken),
            hint: 'tap = copy full',
            monospace: true,
            onTap: () => _copyToClipboard(context, 'APNS token', apnsToken),
          ),
        if (identity != null) ...[
          const Divider(height: 1),
          DebugActionTile(
            label: 'Logout',
            icon: Icons.logout,
            color: Colors.redAccent,
            onTap: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: const Color(0xff1B1B1F),
                  title: const Text(
                    'Выйти из аккаунта?',
                    style: TextStyle(color: Colors.white),
                  ),
                  content: const Text(
                    'Выйти из текущего аккаунта?',
                    style: TextStyle(color: Colors.white70),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Отмена'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text(
                        'Выйти',
                        style: TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  ],
                ),
              );
              if (confirmed != true) return;
              await identity.logout();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Вы вышли'),
                  behavior: SnackBarBehavior.floating,
                  margin: EdgeInsets.all(12),
                ),
              );
              setState(() {});
            },
          ),
        ],
      ],
    );
  }
}

Future<void> _copyToClipboard(
  BuildContext context,
  String label,
  String value,
) async {
  await Clipboard.setData(ClipboardData(text: value));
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
