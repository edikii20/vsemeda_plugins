import 'dart:math';

import 'package:get/get.dart';

enum DebugNetworkFault {
  offline('Нет сети'),
  timeout('Таймаут'),
  brokenBody('Битый ответ'),
  http400('HTTP 400', 400),
  http404('HTTP 404', 404),
  http429('HTTP 429', 429),
  http500('HTTP 500', 500),
  http503('HTTP 503', 503);

  const DebugNetworkFault(this.label, [this.statusCode]);

  final String label;
  final int? statusCode;
}

abstract class DebugNetworkFaults {
  static const delays = <Duration>[
    Duration.zero,
    Duration(seconds: 1),
    Duration(seconds: 3),
    Duration(seconds: 5),
    Duration(seconds: 10),
  ];
  static const chances = <int>[100, 50, 25];

  static final _random = Random();
  static final _delay = Rx<Duration>(Duration.zero);
  static final _fault = Rxn<DebugNetworkFault>();
  static final _chance = RxInt(100);
  static final _urlFilter = RxString('');
  static final _hits = RxInt(0);

  static Duration get delay => _delay.value;
  static DebugNetworkFault? get fault => _fault.value;
  static int get chance => _chance.value;
  static String get urlFilter => _urlFilter.value;
  static int get hits => _hits.value;

  static bool get isActive => delay > Duration.zero || fault != null;

  static void setDelay(Duration value) => _delay.value = value;
  static void setFault(DebugNetworkFault? value) => _fault.value = value;
  static void setChance(int value) => _chance.value = value;
  static void setUrlFilter(String value) => _urlFilter.value = value.trim();
  static void registerHit() => _hits.value++;

  static bool matches(Uri uri) {
    final filter = urlFilter.toLowerCase();
    return filter.isEmpty || uri.toString().toLowerCase().contains(filter);
  }

  static DebugNetworkFault? roll() {
    final current = fault;
    if (current == null) return null;
    return _random.nextInt(100) < chance ? current : null;
  }

  static void reset() {
    _delay.value = Duration.zero;
    _fault.value = null;
    _chance.value = 100;
    _urlFilter.value = '';
    _hits.value = 0;
  }
}
