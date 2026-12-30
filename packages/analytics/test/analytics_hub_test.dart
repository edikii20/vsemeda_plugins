import 'dart:async';

import 'package:analytics/analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _System extends AnalyticsSystem implements SendsEvents {
  _System(this.id, {this.failures = 0, this.missing = const [], this.gate});

  @override
  final String id;
  int failures;
  final List<String> missing;
  final Completer<void>? gate;
  int starts = 0;
  final sent = <(String, AnalyticsParams)>[];

  @override
  String get label => id;

  @override
  List<String> get missingSettings => missing;

  @override
  Future<void> start() async {
    starts++;
    await gate?.future;
    if (failures-- > 0) throw StateError('нет сети');
  }

  @override
  Future<void> send(String name, AnalyticsParams params) async =>
      sent.add((name, params));

  List<String> get names => [for (final (name, _) in sent) name];
}

class _Broken extends _System {
  _Broken(super.id);

  @override
  Future<void> send(String name, AnalyticsParams params) =>
      throw StateError('сломано');
}

class _Commerce extends AnalyticsSystem
    implements TracksCommerce, TracksUser, TracksErrors {
  final log = <String>[];

  @override
  String get id => 'commerce';

  @override
  String get label => id;

  @override
  Future<void> start() async {}

  @override
  Future<void> reportCommerce(CommerceEvent event) async =>
      log.add('${event.runtimeType}');

  @override
  Future<void> setUser(String id) async => log.add('user $id');

  @override
  Future<void> reportError(
    FlutterErrorDetails details, {
    required bool isFatal,
  }) async => log.add('error $isFatal');

  @override
  Future<void> reportErrorGroup(
    String groupId, {
    required String message,
    StackTrace? stackTrace,
  }) async => log.add('group $groupId $message');
}

const _all = {'a', 'b', 'slow', 'fast', 'early', 'late', 'broken'};

void main() {
  late List<String> errors;
  late List<AnalyticsRecord> records;

  setUp(() {
    errors = [];
    records = [];
  });

  AnalyticsHub hub(
    List<AnalyticsSystem> systems, {
    Set<String> disabled = const {},
    int queueLimit = 500,
    Duration startTimeout = const Duration(seconds: 30),
    List<Duration> retryDelays = const [Duration(milliseconds: 1)],
  }) => AnalyticsHub(
    systems,
    disabled: disabled,
    queueLimit: queueLimit,
    startTimeout: startTimeout,
    retryDelays: retryDelays,
    onError: (id, error, _) => errors.add('$id: $error'),
    onSent: records.add,
  );

  test('событие идёт только получателям, которые есть в сборке', () async {
    final a = _System('a'), b = _System('b');
    final analytics = hub([a, b]);
    await analytics.start();
    analytics
      ..send('one', const {'x': 1}, to: {'a', 'нет в сборке'})
      ..send('all', const {}, to: {'a', 'b'})
      ..send('none', const {}, to: {'нет в сборке'});
    expect(a.names, ['one', 'all']);
    expect(b.names, ['all']);
    expect(
      [for (final record in records) record.targets],
      [
        {'a'},
        {'a', 'b'},
        <String>{},
      ],
    );
    expect(records.first.params, {'x': 1});
  });

  test('события до запуска ждут и уходят по порядку', () async {
    final a = _System('a');
    final analytics = hub([a])
      ..send('1', const {}, to: _all)
      ..send('2', const {}, to: _all);
    expect(a.sent, isEmpty);
    await analytics.start();
    analytics.send('3', const {}, to: _all);
    expect(a.names, ['1', '2', '3']);
  });

  test('параметры фиксируются в момент события', () async {
    final a = _System('a');
    final params = <String, Object?>{'x': 1};
    final analytics = hub([a])..send('e', params, to: _all);
    params['x'] = 2;
    await analytics.start();
    expect(a.sent.single.$2, {'x': 1});
  });

  test('медленный запуск одной системы не задерживает другую', () async {
    final gate = Completer<void>();
    final slow = _System('slow', gate: gate), fast = _System('fast');
    final analytics = hub([slow, fast]);
    unawaited(analytics.start());
    expect(await analytics.whenStarted('fast'), isTrue);
    analytics.send('e', const {}, to: _all);
    expect(
      [slow.names, fast.names],
      [
        <String>[],
        ['e'],
      ],
    );
    gate.complete();
    expect(await analytics.whenStarted('slow'), isTrue);
    await pumpEventQueue();
    expect(slow.names, ['e']);
  });

  test('после ошибки запуск повторяется, события не теряются', () async {
    final a = _System('a', failures: 1);
    final analytics = hub([a])..send('e', const {}, to: _all);
    await analytics.start();
    expect(
      [a.starts, a.names, errors.length],
      [
        2,
        ['e'],
        1,
      ],
    );
  });

  test('когда попытки кончились, start пробует снова', () async {
    final a = _System('a', failures: 2);
    final analytics = hub([a])..send('e', const {}, to: _all);
    await analytics.start();
    expect(await analytics.whenStarted('a'), isFalse);
    expect(a.sent, isEmpty);
    await analytics.start();
    await analytics.start();
    expect(
      [a.starts, a.names],
      [
        3,
        ['e'],
      ],
    );
  });

  test('систему можно запустить раньше остальных', () async {
    final early = _System('early');
    final late = _System('late');
    final hub = AnalyticsHub([early, late], onError: (_, _, _) {});

    await hub.start(only: {'early'});
    hub.send('event', const {}, to: _all);
    await pumpEventQueue();
    expect(early.names, ['event']);
    expect(late.starts, 0);

    // Включение в дебаг-панели не должно обгонять запуск.
    hub.setEnabled('late', value: true);
    await pumpEventQueue();
    expect(late.starts, 0);

    await hub.start();
    await pumpEventQueue();
    expect(early.starts, 1);
    expect(late.names, ['event']);
  });

  test('зависший запуск считается ошибкой', () async {
    final a = _System('a', gate: Completer());
    final analytics = hub(
      [a],
      startTimeout: const Duration(milliseconds: 5),
      retryDelays: const [],
    );
    await analytics.start();
    expect(await analytics.whenStarted('a'), isFalse);
    expect(errors.single, contains('TimeoutException'));
  });

  test('ненастроенная система не запускается и не мешает другим', () async {
    final a = _System('a', missing: ['apiKey']), b = _System('b');
    final analytics = hub([a, b]);
    await analytics.start();
    analytics.send('e', const {}, to: _all);
    expect(records.last.targets, {'b'});
    expect(await analytics.whenStarted('a'), isFalse);
    expect(
      [a.starts, a.sent.length, b.names],
      [
        0,
        0,
        ['e'],
      ],
    );
  });

  test('выключенная система не запускается, пока её не включат', () async {
    final a = _System('a');
    final analytics = hub([a], disabled: {'a'});
    await analytics.start();
    analytics.send('1', const {}, to: _all);
    expect(records.last.targets, isEmpty);
    expect(a.starts, 0);
    analytics.setEnabled('a', value: true);
    await pumpEventQueue();
    analytics.send('2', const {}, to: _all);
    expect(records.last.targets, {'a'});
    analytics.setEnabled('a', value: false);
    analytics.send('3', const {}, to: _all);
    expect(records.last.targets, isEmpty);
    expect(
      [a.starts, a.names],
      [
        1,
        ['2'],
      ],
    );
  });

  test('выключение удаляет то, что ждало в очереди', () async {
    final a = _System('a');
    final analytics = hub([a])
      ..send('1', const {}, to: _all)
      ..setEnabled('a', value: false)
      ..setEnabled('a', value: true);
    await analytics.start();
    expect(a.sent, isEmpty);
  });

  test('ошибка отправки не доходит до приложения', () async {
    final broken = _Broken('broken'), b = _System('b');
    final analytics = hub([broken, b]);
    await analytics.start();
    analytics.send('e', const {}, to: _all);
    await pumpEventQueue();
    expect(b.names, ['e']);
    expect(errors, ['broken: Bad state: сломано']);
  });

  test('в переполненной очереди остаются последние события', () async {
    final a = _System('a');
    final analytics = hub([a], queueLimit: 2);
    for (final name in ['1', '2', '3', '4']) {
      analytics.send(name, const {}, to: _all);
    }
    await analytics.start();
    expect(a.names, ['3', '4']);
    expect(errors, hasLength(1));
  });

  test('особые вызовы получает только тот, кто их умеет', () async {
    final commerce = _Commerce(), plain = _System('plain');
    final analytics = hub([plain, commerce]);
    await analytics.start();
    analytics
      ..reportCommerce(const CommerceScreen(name: 'home'))
      ..setUser('7')
      ..reportError(const FlutterErrorDetails(exception: 'boom'), isFatal: true)
      ..reportErrorGroup('g', message: 'm')
      ..setProfile(city: 'Москва')
      ..reportAppOpen('app://x')
      ..reportAttribution('x', const {})
      ..refreshPushPermission();
    expect(commerce.log, [
      'CommerceScreen',
      'user 7',
      'error true',
      'group g m',
    ]);
    expect(plain.sent, isEmpty);
    expect(
      [
        for (final record in records)
          (record.name, record.targets.length, record.isCommerce),
      ],
      [
        ('CommerceScreen', 1, true),
        ('setUser', 1, false),
        ('error', 1, false),
        ('g', 1, false),
        ('setProfile', 0, false),
        ('appOpen', 0, false),
        ('attribution', 0, false),
      ],
    );
  });

  test('одинаковые id недопустимы', () {
    expect(() => hub([_System('a'), _System('a')]), throwsArgumentError);
  });
}
