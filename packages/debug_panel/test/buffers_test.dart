import 'package:debug_panel/debug_panel.dart';
import 'package:debug_panel/src/infrastructure/debug_ring_buffer.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  tearDown(() {
    DebugPanelGate.host = null;
    DebugBuffers.logs.clear();
    DebugBuffers.analytics.clear();
  });

  test('без хоста и с выключенным хостом панель недоступна', () {
    expect(DebugPanel.isEnabled, isFalse);
    DebugPanel.configure(TestHost(enabled: false));
    expect(DebugPanel.isEnabled, isFalse);
    DebugPanel.configure(TestHost());
    expect(DebugPanel.isEnabled, isTrue);
    expect(DebugPanelGate.currentEnv, 'dev');
  });

  test('выключенная панель ничего не записывает', () {
    DebugPanel.configure(TestHost(enabled: false));
    DebugBuffers.pushLog(LogLevel.info, 'x');
    DebugBuffers.pushAnalytics(_event('x'));
    expect(DebugBuffers.logs.value, isEmpty);
    expect(DebugBuffers.analytics.value, isEmpty);
  });

  test('события аналитики попадают в историю и в поток', () async {
    DebugPanel.configure(TestHost());
    final next = DebugBuffers.analyticsStream.first;
    DebugBuffers.pushAnalytics(_event('open'));
    expect((await next).eventName, 'open');
    expect(DebugBuffers.analytics.value.single.eventName, 'open');
  });

  test('буфер хранит последние записи и встаёт на паузу', () {
    final buffer = DebugRingBuffer<int>(maxSize: 2)
      ..add(1)
      ..add(2)
      ..add(3);
    expect(buffer.value, [2, 3]);
    buffer
      ..setPaused(paused: true)
      ..add(4);
    expect(buffer.value, [2, 3]);
  });
}

AnalyticsEntry _event(String name) => AnalyticsEntry(
  time: DateTime(2026),
  eventName: name,
  eventClass: 'Event',
  data: const {},
);
