import 'dart:io';

import 'package:debug_panel/debug_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'support.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final storage = Directory.systemTemp.createTempSync('debug_panel');

  setUpAll(() async {
    void mock(String channel, Object? Function(MethodCall) reply) =>
        binding.defaultBinaryMessenger.setMockMethodCallHandler(
          MethodChannel(channel),
          (call) async => reply(call),
        );
    mock('plugins.flutter.io/path_provider', (_) => storage.path);
    mock(
      'plugins.it_nomads.com/flutter_secure_storage',
      (_) => <String, String>{},
    );
    mock('debug_panel/thermal', (_) => <String, Object?>{'platform': 'ios'});
    await GetStorage.init();
  });

  tearDownAll(() => storage.deleteSync(recursive: true));

  tearDown(() {
    Get.reset();
    DebugPanelGate.host = null;
  });

  Widget app() => GetMaterialApp(
    builder: (_, child) => DebugPanelOverlay(child: child!),
    navigatorObservers: [DebugNavigatorObserver()],
    home: const Text('приложение'),
  );

  testWidgets('выключенная панель не рисует кнопку', (tester) async {
    DebugPanel.configure(TestHost(enabled: false));
    DebugPanel.init();
    await tester.pumpWidget(app());
    expect(find.text('приложение'), findsOneWidget);
    expect(find.byIcon(Icons.bug_report), findsNothing);
  });

  testWidgets('меню открывается, каждая вкладка строится', (tester) async {
    DebugPanel.configure(TestHost());
    DebugPanel.init();
    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 300));
    DebugPanel.open();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Дебаг-меню'), findsOneWidget);

    final tabs = tester.widgetList(find.byType(Tab)).length;
    expect(tabs, greaterThan(5));
    final controller = tester.widget<TabBar>(find.byType(TabBar)).controller!;
    for (var i = 0; i < tabs; i++) {
      controller.animateTo(i);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: 'вкладка $i');
    }
    // У хоста нет окружения и пользователя — раздела «Конфиг» нет.
    expect(find.text('Конфиг'), findsNothing);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Дебаг-меню'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
