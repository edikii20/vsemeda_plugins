import 'dart:convert';

import 'package:debug_panel/debug_panel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void asset(String? content) => TestDefaultBinaryMessengerBinding
      .instance
      .defaultBinaryMessenger
      .setMockMessageHandler(
        'flutter/assets',
        (_) async =>
            content == null ? null : ByteData.sublistView(utf8.encode(content)),
      );

  setUp(rootBundle.clear);

  test('читает версии, сборки и разделы', () async {
    asset(
      jsonEncode([
        {
          'version': '4.2.1',
          'build': 7,
          'date': '2026-12-29',
          'sections': [
            {
              'title': 'Новое',
              'changes': ['A', 'B'],
            },
          ],
        },
        {'version': '4.2.0'},
      ]),
    );
    final versions = await const DebugAssetChangelog().load();
    expect(versions, hasLength(2));
    expect(versions.first.build, '7');
    expect(versions.first.sections.single.changes, ['A', 'B']);
    expect(versions.last.sections, isEmpty);
  });

  test('нет файла или он битый — список пустой', () async {
    asset(null);
    expect(await const DebugAssetChangelog('a.json').load(), isEmpty);
    asset('{');
    expect(await const DebugAssetChangelog('b.json').load(), isEmpty);
  });
}
