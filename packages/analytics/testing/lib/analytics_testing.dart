import 'dart:async';
import 'dart:convert';
import 'dart:io';

// ignore: implementation_imports
import 'package:appmetrica_plugin/src/platform/pigeon/appmetrica_api_pigeon.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Записывает всё, что приложение отправляет в SDK аналитики, на границе
/// с нативным кодом: систему, метод и аргументы. Запись сверяется с эталоном,
/// поэтому случайно изменённое событие сразу видно.
class SdkRecorder {
  static const _codec = StandardMethodCodec();
  static final _dartVersion = RegExp(r'^\d+\.\d+\.\d+ .*on ".*"$');

  final _lines = <String>[];
  final _report = <String>[];

  TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void attach({required String documentsPath}) {
    _messenger.allMessagesHandler = (channel, handler, message) async {
      if (channel.contains('path_provider')) {
        return _codec.encodeSuccessEnvelope(documentsPath);
      }
      if (channel == 'callbacks') return _codec.encodeSuccessEnvelope(null);
      if (channel.contains('appmetrica')) {
        final arguments = message == null
            ? null
            : AppMetricaPigeon.codec.decodeMessage(message);
        add('appmetrica', channel.split('.').last, arguments);
        return AppMetricaPigeon.codec.encodeMessage(<Object?>[null]);
      }
      final system = switch (channel) {
        'af-api' => 'appsflyer',
        'mindbox.cloud/flutter-sdk' => 'mindbox',
        'flutter_meta_appads_sdk' => 'facebook',
        'tiktok_events_sdk' => 'tiktok',
        _ => null,
      };
      if (system == null) return handler?.call(message);
      final MethodCall(:method, :arguments) = _codec.decodeMethodCall(message);
      if (method != 'writeNativeLog') add(system, method, arguments);
      if (method == 'startSDKwithHandler') {
        Future<void>.delayed(
          Duration.zero,
          () => callFromNative(channel, const MethodCall('onSuccess')),
        );
      }
      return _codec.encodeSuccessEnvelope(switch (method) {
        'getAppsFlyerUID' => 'af-uid',
        'getDeviceUUID' => 'mindbox-uuid',
        'initialize' => 'ok',
        'getFbAnonId' => Uint8List.fromList([10, 7, ...utf8.encode('fb-anon')]),
        _ => null,
      });
    };
  }

  Future<void> callFromNative(String channel, MethodCall call) => _messenger
      .handlePlatformMessage(channel, _codec.encodeMethodCall(call), (_) {});

  void add(String target, String method, Object? arguments) =>
      _lines.add('$target.$method ${jsonEncode(_readable(arguments))}');

  /// Выполняет [call] и записывает всё, что ушло в SDK, под именем [name].
  /// Порядок систем между собой не важен.
  Future<void> record(String name, FutureOr<void> Function() call) async {
    await call();
    await pumpEventQueue(times: 50);
    _report
      ..add('## $name')
      ..addAll([..._lines]..sort());
    _lines.clear();
  }

  /// Сверяет запись с эталоном. С `UPDATE_ANALYTICS=1` обновляет эталон.
  void expectMatches(String goldenPath) {
    final golden = File(goldenPath);
    final actual = '${_report.join('\n')}\n';
    if (Platform.environment['UPDATE_ANALYTICS'] == '1') {
      golden
        ..createSync(recursive: true)
        ..writeAsStringSync(actual);
    }
    expect(actual, golden.readAsStringSync());
  }

  Object? _readable(Object? value) => switch (value) {
    null || num() || bool() => value,
    final String text => _dartVersion.hasMatch(text) ? '<dart>' : text,
    final Uint8List bytes => utf8.decode(bytes, allowMalformed: true),
    final List<Object?> list => [for (final item in list) _readable(item)],
    final Map<Object?, Object?> map => {
      for (final MapEntry(:key, :value) in map.entries)
        '$key': _readable(value),
    },
    final Enum item => item.name,
    // У сообщений pigeon есть encode() со списком полей.
    // ignore: avoid_dynamic_calls
    _ => _readable((value as dynamic).encode()),
  };
}
