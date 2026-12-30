import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Если тег ядра в системе отличается от тега в приложении, pub не соберёт
/// зависимости. Заметно это только после публикации, поэтому проверяем заранее.
void main() {
  test('ядро и системы выходят одной версией', () {
    String version(File file) => RegExp(
      r'^version: (.+)$',
      multiLine: true,
    ).firstMatch(file.readAsStringSync())!.group(1)!;

    final core = version(File('pubspec.yaml'));
    expect(version(File('testing/pubspec.yaml')), core);
    final systems = Directory('systems').listSync().whereType<Directory>();
    expect(systems, isNotEmpty);
    for (final system in systems) {
      final pubspec = File('${system.path}/pubspec.yaml');
      expect(version(pubspec), core, reason: system.path);
      expect(
        pubspec.readAsStringSync(),
        contains('ref: analytics-v$core\n'),
        reason: system.path,
      );
    }
  });
}
