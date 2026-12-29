import 'dart:convert';

import 'package:debug_panel/src/debug_panel_host.dart';
import 'package:flutter/services.dart';

/// Changelog из JSON-ассета, который приложение генерирует из git на сборке.
///
/// Формат: `[{version, build, date, sections: [{title, changes: []}]}]`. Нет
/// файла или он битый — секция покажет пустое состояние.
class DebugAssetChangelog implements DebugChangelogProvider {
  final String asset;

  const DebugAssetChangelog([this.asset = 'generated/debug_changelog.json']);

  @override
  Future<List<DebugChangelogVersion>> load() async {
    try {
      final versions = jsonDecode(await rootBundle.loadString(asset)) as List;
      return [
        for (final version in versions.cast<Map<String, dynamic>>())
          DebugChangelogVersion(
            version: '${version['version'] ?? '?'}',
            build: version['build']?.toString(),
            date: version['date']?.toString(),
            sections: [
              for (final section
                  in (version['sections'] as List? ?? const [])
                      .cast<Map<String, dynamic>>())
                DebugChangelogSection(
                  title: '${section['title'] ?? ''}',
                  changes: [
                    for (final change
                        in section['changes'] as List? ?? const [])
                      '$change',
                  ],
                ),
            ],
          ),
      ];
    } on Object catch (_) {
      return const [];
    }
  }
}
