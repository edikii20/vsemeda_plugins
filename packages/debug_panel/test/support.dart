import 'dart:convert';
import 'dart:typed_data';

import 'package:debug_panel/debug_panel.dart';
import 'package:dio/dio.dart';

class TestHost extends DebugPanelHost {
  TestHost({this.enabled = true, this.changelog});

  @override
  final bool enabled;

  @override
  final DebugChangelogProvider? changelog;

  @override
  DebugAppInfo get appInfo => const DebugAppInfo(
    brand: 'test',
    env: 'DEV',
    appVersion: '1.0.0',
    buildNumber: '1',
  );
}

class StubAdapter implements HttpClientAdapter {
  StubAdapter({this.status = 200});

  final int status;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    return ResponseBody.fromString(
      jsonEncode({'ok': true}),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
