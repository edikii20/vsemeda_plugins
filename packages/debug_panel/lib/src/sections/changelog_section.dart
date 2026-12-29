import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:debug_panel/src/widgets/debug_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _kAccent = Color(0xffA48BFF);
const _kBg = Color(0xff0F0F12);

/// Группировка записей по номеру версии (в одной версии может быть много
/// сборок), новее — выше.
List<_VersionGroup> _groupByVersion(List<DebugChangelogVersion> versions) {
  final order = <String>[];
  final map = <String, List<DebugChangelogVersion>>{};
  for (final v in versions) {
    map
        .putIfAbsent(v.version, () {
          order.add(v.version);
          return [];
        })
        .add(v);
  }
  return [for (final k in order) _VersionGroup(k, map[k]!)];
}

bool _isCurrentVersion(String version) {
  final v = DebugPanelGate.host?.appInfo.appVersion;
  return v != null && version == v;
}

String? get _currentBuild => DebugPanelGate.host?.appInfo.buildNumber;

/// Секция «Что нового» в «Инфо». Свёрнута по умолчанию; в раскрытом виде
/// показывает только ИЗМЕНЕНИЯ ТЕКУЩЕЙ СБОРКИ (с ограничением по высоте), а
/// ниже — переход на полноценную страницу со всеми версиями и сборками.
class ChangelogSection extends StatefulWidget {
  const ChangelogSection({super.key});

  @override
  State<ChangelogSection> createState() => _ChangelogSectionState();
}

class _ChangelogSectionState extends State<ChangelogSection> {
  bool _loading = true;
  List<DebugChangelogVersion> _versions = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final provider = DebugPanelGate.host?.changelog;
    if (provider == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    List<DebugChangelogVersion> result;
    try {
      result = await provider.load();
    } on Object catch (_) {
      result = const [];
    }
    if (!mounted) return;
    setState(() {
      _versions = result;
      _loading = false;
    });
  }

  /// Запись текущей сборки (version + build из appInfo); при промахе —
  /// самая свежая версия.
  DebugChangelogVersion? get _current {
    if (_versions.isEmpty) return null;
    final info = DebugPanelGate.host?.appInfo;
    final v = info?.appVersion;
    final b = info?.buildNumber;
    for (final e in _versions) {
      if (e.version == v && e.build == b) return e;
    }
    for (final e in _versions) {
      if (e.version == v) return e;
    }
    return _versions.first;
  }

  String? get _currentLabel {
    final info = DebugPanelGate.host?.appInfo;
    final v = info?.appVersion;
    if (v == null) return null;
    final b = info?.buildNumber;
    return b == null ? v : '$v ($b)';
  }

  void _openFull() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangelogPage(versions: _versions),
        settings: const RouteSettings(name: '_debug_changelog'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (DebugPanelGate.host?.changelog == null) {
      return const SizedBox.shrink();
    }

    return DebugSection(
      title:
          'Что нового'
          '${_currentLabel != null ? ' · $_currentLabel' : ''}',
      icon: Icons.new_releases_outlined,
      children: [
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          )
        else if (_versions.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Text(
              'Changelog пуст. Он генерируется из git-истории при сборке '
              '(pre_build.sh → tool/gen_changelog.dart).',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          )
        else ...[
          // Только текущая сборка, с ограничением по высоте.
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 400),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                child: _BuildBlock(entry: _current!, isCurrent: true),
              ),
            ),
          ),
          const Divider(height: 1, color: Color(0x12FFFFFF)),
          DebugActionTile(
            label: 'Открыть чейнджлог',
            icon: Icons.arrow_forward,
            subtitle: 'Все версии и сборки',
            onTap: _openFull,
          ),
        ],
      ],
    );
  }
}

/// Полноэкранная страница со всеми версиями и сборками.
class ChangelogPage extends StatelessWidget {
  final List<DebugChangelogVersion> versions;
  const ChangelogPage({required this.versions, super.key});

  Future<void> _copyAll(BuildContext context) async {
    final text = _groupByVersion(versions)
        .map((g) {
          final builds = g.builds
              .map((b) {
                final head = [
                  'build ${b.build ?? '—'}',
                  if (b.date != null) '· ${b.date}',
                ].join(' ');
                final body = b.sections
                    .map((s) {
                      final changes = s.changes
                          .map(
                            (c) =>
                                '      • ${c.replaceAll('\n', '\n        ')}',
                          )
                          .join('\n');
                      return '    ${s.title}\n$changes';
                    })
                    .join('\n');
                return '  $head\n$body';
              })
              .join('\n');
          return '${g.version}\n$builds';
        })
        .join('\n\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Changelog скопирован'),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.all(12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groupByVersion(versions);
    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: _kBg,
        appBarTheme: const AppBarTheme(
          backgroundColor: _kBg,
          elevation: 0,
          foregroundColor: Colors.white,
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Чейнджлог'),
          actions: [
            if (versions.isNotEmpty)
              IconButton(
                tooltip: 'Скопировать всё',
                icon: const Icon(Icons.copy_all),
                onPressed: () => _copyAll(context),
              ),
          ],
        ),
        body: groups.isEmpty
            ? const Center(
                child: Text(
                  'Changelog пуст',
                  style: TextStyle(color: Colors.white38),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 6),
                itemCount: groups.length,
                itemBuilder: (_, i) => _VersionGroupBlock(
                  group: groups[i],
                  isCurrentVersion: _isCurrentVersion(groups[i].version),
                  currentBuild: _currentBuild,
                  showTopDivider: i > 0,
                ),
              ),
      ),
    );
  }
}

class _VersionGroup {
  final String version;
  final List<DebugChangelogVersion> builds;
  const _VersionGroup(this.version, this.builds);
}

/// Блок одной версии: заголовок с номером версии и вложенный список сборок.
class _VersionGroupBlock extends StatelessWidget {
  final _VersionGroup group;
  final bool isCurrentVersion;
  final String? currentBuild;
  final bool showTopDivider;

  const _VersionGroupBlock({
    required this.group,
    required this.isCurrentVersion,
    required this.currentBuild,
    required this.showTopDivider,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTopDivider)
          Container(
            height: 1,
            margin: const EdgeInsets.symmetric(horizontal: 14),
            color: const Color(0x12FFFFFF),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    group.version,
                    style: TextStyle(
                      color: isCurrentVersion ? _kAccent : Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (isCurrentVersion) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _kAccent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: _kAccent.withValues(alpha: 0.5),
                        ),
                      ),
                      child: const Text(
                        'текущая',
                        style: TextStyle(
                          color: _kAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  Text(
                    '${group.builds.length} сборк${_plural(group.builds.length)}',
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                ],
              ),
              for (final b in group.builds)
                _BuildBlock(
                  entry: b,
                  isCurrent: isCurrentVersion && b.build == currentBuild,
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _plural(int n) {
    if (n % 10 == 1 && n % 100 != 11) return 'а';
    if ([2, 3, 4].contains(n % 10) && !(n % 100 >= 12 && n % 100 <= 14)) {
      return 'и';
    }
    return '';
  }
}

class _BuildBlock extends StatelessWidget {
  final DebugChangelogVersion entry;
  final bool isCurrent;

  const _BuildBlock({required this.entry, required this.isCurrent});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.build_outlined,
                size: 12,
                color: isCurrent ? _kAccent : Colors.white38,
              ),
              const SizedBox(width: 6),
              Text(
                'build ${entry.build ?? '—'}',
                style: TextStyle(
                  color: isCurrent ? _kAccent : Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (entry.date != null) ...[
                const SizedBox(width: 8),
                Text(
                  entry.date!,
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ],
          ),
          for (final s in entry.sections) _Section(s),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final DebugChangelogSection section;

  const _Section(this.section);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            section.title,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          for (final c in section.changes)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 6, right: 8),
                    child: _Dot(),
                  ),
                  Expanded(child: _Change(c)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Change extends StatelessWidget {
  final String text;

  const _Change(this.text);

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          lines.first,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12.5,
            height: 1.35,
          ),
        ),
        if (lines.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              lines.skip(1).join('\n'),
              style: const TextStyle(
                color: Colors.white38,
                fontSize: 11.5,
                height: 1.35,
              ),
            ),
          ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 4,
      height: 4,
      decoration: const BoxDecoration(
        color: Colors.white38,
        shape: BoxShape.circle,
      ),
    );
  }
}
