import 'dart:ui';

import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/sections/about_section.dart';
import 'package:debug_panel/src/sections/analytics_section.dart';
import 'package:debug_panel/src/sections/analytics_sending_section.dart';
import 'package:debug_panel/src/sections/changelog_section.dart';
import 'package:debug_panel/src/sections/debug_tools_section.dart';
import 'package:debug_panel/src/sections/deeplink_routes_section.dart';
import 'package:debug_panel/src/sections/deeplink_section.dart';
import 'package:debug_panel/src/sections/device_info_section.dart';
import 'package:debug_panel/src/sections/environment_section.dart';
import 'package:debug_panel/src/sections/export_report_section.dart'
    show openExportReportSheet;
import 'package:debug_panel/src/sections/identity_section.dart';
import 'package:debug_panel/src/sections/inspector_section.dart';
import 'package:debug_panel/src/sections/logs_section.dart';
import 'package:debug_panel/src/sections/network_faults_section.dart';
import 'package:debug_panel/src/sections/network_section.dart';
import 'package:debug_panel/src/sections/onboarding_section.dart';
import 'package:debug_panel/src/sections/overrides_section.dart';
import 'package:debug_panel/src/sections/performance_section.dart';
import 'package:debug_panel/src/sections/routes_section.dart';
import 'package:debug_panel/src/sections/showcases_section.dart';
import 'package:debug_panel/src/sections/storage_section.dart';
import 'package:debug_panel/src/sections/tap_zones_section.dart';
import 'package:flutter/material.dart';

class _Group {
  final String label;
  final IconData icon;
  final List<Widget> sections;
  const _Group(this.label, this.icon, this.sections);
}

/// Собирает список групп/секций под возможности подключённого host.
/// Секции, которым нужен адаптер, добавляются только если он предоставлен —
/// пустые группы при этом отбрасываются.
List<_Group> _buildGroups() {
  final host = DebugPanelGate.host;
  final hasShowcases = (host?.showcases ?? const []).isNotEmpty;
  final hasDeeplinkRoutes =
      host?.replayDeeplink != null &&
      (host?.deeplinkTemplates ?? const []).isNotEmpty;

  final raw = <_Group>[
    const _Group('Инфо', Icons.info_outline, [
      ChangelogSection(),
      AboutSection(),
      DeviceInfoSection(),
    ]),
    const _Group('Сеть', Icons.cloud_outlined, [NetworkSection()]),
    const _Group('Логи', Icons.subject, [LogsSection()]),
    _Group('Аналитика', Icons.analytics_outlined, [
      if (host?.analyticsSending != null)
        AnalyticsSendingSection(controller: host!.analyticsSending!),
      const AnalyticsSection(),
    ]),
    _Group('Конфиг', Icons.tune, [
      if (host?.environment != null) const EnvironmentSection(),
      if (host?.remoteConfig != null)
        OverridesSection(
          title: 'Remote Config',
          controller: host!.remoteConfig!,
          routeName: '_debug_remote_config',
        ),
      if (host?.appSettings != null)
        OverridesSection(
          title: 'App Settings',
          icon: Icons.settings_applications_outlined,
          controller: host!.appSettings!,
          routeName: '_debug_app_settings',
        ),
    ]),
    _Group('Диплинки', Icons.link, [
      if (hasDeeplinkRoutes) const DeeplinkRoutesSection(),
      const DeeplinkSection(),
    ]),
    _Group('Состояние', Icons.storage, [
      if (host?.identity != null) const IdentitySection(),
      const StorageSection(),
      if (hasShowcases) const ShowcasesSection(),
      if (host?.resetOnboarding != null) const OnboardingSection(),
    ]),
    const _Group('Производительность', Icons.speed, [PerformanceSection()]),
    const _Group('Инструменты отладки', Icons.handyman_outlined, [
      DebugToolsSection(),
      NetworkFaultsSection(),
      TapZonesSection(),
    ]),
    const _Group('Навигация', Icons.alt_route, [RoutesSection()]),
    for (final inspector in host?.inspectors ?? const <DebugInspector>[])
      _Group(inspector.title, inspector.icon, [
        InspectorSection(inspector: inspector),
      ]),
  ];

  return raw.where((g) => g.sections.isNotEmpty).toList();
}

/// Полноэкранный модальный диалог с дебаг-меню. Вызывается через
/// `Get.dialog(const DebugPanelDialog())`. Сверху расположены табы по
/// группам секций, ниже — скроллируемый список карточек.
class DebugPanelDialog extends StatefulWidget {
  final String? initialGroup;

  const DebugPanelDialog({super.key, this.initialGroup});

  @override
  State<DebugPanelDialog> createState() => _DebugPanelDialogState();
}

class _DebugPanelDialogState extends State<DebugPanelDialog>
    with TickerProviderStateMixin {
  late final TabController _tabController;
  late final List<_Group> _groups;

  @override
  void initState() {
    super.initState();
    _groups = _buildGroups();
    _tabController = TabController(
      length: _groups.length,
      vsync: this,
      initialIndex: _groups
          .indexWhere((group) => group.label == widget.initialGroup)
          .clamp(0, _groups.length - 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final dialogWidth = size.width * 0.94;
    final dialogHeight = size.height * 0.88;

    return Theme(
      data: _dialogTheme,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            // Затемнение + лёгкий blur за диалогом
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.of(context).maybePop(),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                  child: Container(color: const Color(0xAA000000)),
                ),
              ),
            ),
            Center(
              child: Container(
                width: dialogWidth,
                height: dialogHeight,
                margin: const EdgeInsets.symmetric(vertical: 24),
                decoration: BoxDecoration(
                  color: const Color(0xff14141A),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xff2D2D38)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 24,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    _Header(onClose: () => Navigator.of(context).maybePop()),
                    _GroupTabs(controller: _tabController, groups: _groups),
                    const Divider(
                      height: 1,
                      color: Color(0xff2D2D38),
                      thickness: 1,
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        physics: const BouncingScrollPhysics(),
                        children: _groups
                            .map((g) => _SectionList(sections: g.sections))
                            .toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

ThemeData get _dialogTheme => ThemeData.dark().copyWith(
  scaffoldBackgroundColor: const Color(0xff14141A),
  colorScheme: const ColorScheme.dark(
    primary: Color(0xffA48BFF),
    secondary: Color(0xff8B5CF6),
    surface: Color(0xff1F1F26),
  ),
  textTheme: ThemeData.dark().textTheme.apply(
    bodyColor: Colors.white,
    displayColor: Colors.white,
  ),
  iconTheme: const IconThemeData(color: Colors.white70),
  snackBarTheme: const SnackBarThemeData(
    backgroundColor: Color(0xff2A2A30),
    contentTextStyle: TextStyle(color: Colors.white),
    behavior: SnackBarBehavior.floating,
  ),
  dividerColor: const Color(0xff2D2D38),
  // Без ripple/splash в дебаг-меню — тестировщикам он мешает читать
  // плотные списки логов и стека.
  splashFactory: NoSplash.splashFactory,
  splashColor: Colors.transparent,
  highlightColor: Colors.transparent,
  hoverColor: Colors.transparent,
  focusColor: Colors.transparent,
);

class _Header extends StatelessWidget {
  final VoidCallback onClose;
  const _Header({required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 8, 10),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xffA48BFF), Color(0xff7C5CFF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.bug_report, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Дебаг-меню',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  'QA · Инструменты разработчика',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Поделиться отчётом',
            icon: const Icon(Icons.ios_share, color: Colors.white70),
            onPressed: () => openExportReportSheet(context),
          ),
          IconButton(
            tooltip: 'Закрыть',
            icon: const Icon(Icons.close_rounded, color: Colors.white70),
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

class _GroupTabs extends StatelessWidget {
  final TabController controller;
  final List<_Group> groups;
  const _GroupTabs({required this.controller, required this.groups});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: TabBar(
        controller: controller,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: const Color(0xff1F1F26),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xff3D3D4A)),
        ),
        dividerColor: Colors.transparent,
        labelColor: Colors.white,
        unselectedLabelColor: Colors.white54,
        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(fontSize: 12),
        padding: const EdgeInsets.symmetric(vertical: 4),
        tabs: groups
            .map(
              (g) => Tab(
                height: 36,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(g.icon, size: 14),
                      const SizedBox(width: 6),
                      Text(g.label),
                    ],
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _SectionList extends StatelessWidget {
  final List<Widget> sections;
  const _SectionList({required this.sections});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 6),
      physics: const BouncingScrollPhysics(),
      children: [...sections, const SizedBox(height: 12)],
    );
  }
}
