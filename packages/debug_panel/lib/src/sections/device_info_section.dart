import 'dart:io';

import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

class DeviceInfoSection extends StatefulWidget {
  const DeviceInfoSection({super.key});

  @override
  State<DeviceInfoSection> createState() => _DeviceInfoSectionState();
}

class _DeviceInfoSectionState extends State<DeviceInfoSection> {
  Map<String, String> _device = {};
  Map<Permission, PermissionStatus> _permissions = {};
  bool _loading = true;

  static const _trackedPermissions = <Permission>[
    Permission.notification,
    Permission.locationWhenInUse,
    Permission.location,
    Permission.camera,
    Permission.photos,
    Permission.appTrackingTransparency,
    Permission.storage,
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final info = DeviceInfoPlugin();
    final result = <String, String>{};
    try {
      if (Platform.isIOS) {
        final i = await info.iosInfo;
        result['Model'] = i.utsname.machine;
        result['Name'] = i.name;
        result['System'] = '${i.systemName} ${i.systemVersion}';
        result['Localized model'] = i.localizedModel;
        result['identifierForVendor'] = i.identifierForVendor ?? '—';
        result['isPhysicalDevice'] = i.isPhysicalDevice.toString();
      } else if (Platform.isAndroid) {
        final a = await info.androidInfo;
        result['Model'] = '${a.manufacturer} ${a.model}';
        result['Brand'] = a.brand;
        result['Device'] = a.device;
        result['Hardware'] = a.hardware;
        result['SDK'] = 'API ${a.version.sdkInt} (${a.version.release})';
        result['fingerprint'] = a.fingerprint;
        result['isPhysicalDevice'] = a.isPhysicalDevice.toString();
      } else {
        result['Platform'] = Platform.operatingSystem;
        result['OS version'] = Platform.operatingSystemVersion;
      }
    } on Object catch (e) {
      result['error'] = e.toString();
    }
    _device = result;

    final perms = <Permission, PermissionStatus>{};
    for (final p in _trackedPermissions) {
      try {
        perms[p] = await p.status;
      } on Object catch (_) {}
    }
    _permissions = perms;

    if (!mounted) return;
    setState(() => _loading = false);
  }

  String _permName(Permission p) {
    final s = p.toString();
    return s.startsWith('Permission.') ? s.substring(11) : s;
  }

  Color _permColor(PermissionStatus s) {
    if (s.isGranted) return Colors.greenAccent;
    if (s.isLimited || s.isProvisional) return Colors.yellowAccent;
    if (s.isPermanentlyDenied) return Colors.redAccent;
    return Colors.white54;
  }

  /// `null`, если приложение не настраивало ScreenUtil.
  double? get _screenUtilScale {
    try {
      return ScreenUtil().scaleWidth;
    } on Object catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final hostLocale = DebugPanelGate.host?.currentLocale;

    return Column(
      children: [
        DebugSection(
          title: 'Device',
          icon: Icons.phone_iphone,
          trailing: IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70, size: 18),
            onPressed: _load,
          ),
          children: _loading
              ? [
                  const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ]
              : withRowDividers(
                  _device.entries
                      .map((e) => DebugTile(label: e.key, value: e.value))
                      .toList(),
                ),
        ),
        DebugSection(
          title: 'Screen',
          icon: Icons.aspect_ratio,
          children: withRowDividers([
            DebugTile(
              label: 'Physical size',
              value:
                  '${mq.size.width.toStringAsFixed(1)} × ${mq.size.height.toStringAsFixed(1)} pt',
            ),
            DebugTile(
              label: 'Pixel ratio',
              value: mq.devicePixelRatio.toStringAsFixed(2),
            ),
            DebugTile(
              label: 'Pixel size',
              value:
                  '${(mq.size.width * mq.devicePixelRatio).toStringAsFixed(0)} × ${(mq.size.height * mq.devicePixelRatio).toStringAsFixed(0)} px',
            ),
            DebugTile(
              label: 'Text scale',
              value: mq.textScaler.scale(14).toStringAsFixed(2),
            ),
            DebugTile(label: 'Orientation', value: mq.orientation.name),
            if (_screenUtilScale case final scale?)
              DebugTile(
                label: 'ScreenUtil designSize',
                value: '$scale (width scale)',
              ),
            DebugTile(
              label: 'Safe area top',
              value: mq.padding.top.toStringAsFixed(1),
            ),
            DebugTile(
              label: 'Safe area bottom',
              value: mq.padding.bottom.toStringAsFixed(1),
            ),
            DebugTile(
              label: 'Locale',
              value: hostLocale ?? Get.locale?.toLanguageTag() ?? '—',
            ),
            DebugTile(
              label: 'Platform brightness',
              value: mq.platformBrightness.name,
            ),
          ]),
        ),
        DebugSection(
          title: 'Permissions',
          icon: Icons.verified_user_outlined,
          trailing: IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70, size: 18),
            onPressed: _load,
          ),
          children: [
            ...withRowDividers(
              _permissions.entries.map((e) {
                return DebugTile(
                  label: _permName(e.key),
                  value: e.value.toString().split('.').last,
                  copyable: false,
                  trailing: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _permColor(e.value),
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              }).toList(),
            ),
            const DebugTileDivider(),
            const DebugActionTile(
              label: 'Open app settings',
              icon: Icons.settings,
              onTap: openAppSettings,
            ),
          ],
        ),
      ],
    );
  }
}
