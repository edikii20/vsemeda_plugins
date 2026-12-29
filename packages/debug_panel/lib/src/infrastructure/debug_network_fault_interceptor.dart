import 'dart:io';

import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/infrastructure/debug_buffers.dart';
import 'package:debug_panel/src/infrastructure/debug_network_faults.dart';
import 'package:debug_panel/src/infrastructure/debug_network_interceptor.dart';
import 'package:dio/dio.dart';

class DebugNetworkFaultInterceptor extends Interceptor {
  static const _defaultTimeout = Duration(seconds: 12);

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!DebugPanelGate.isEnabled ||
        !DebugNetworkFaults.isActive ||
        !DebugNetworkFaults.matches(options.uri)) {
      handler.next(options);
      return;
    }
    final delay = DebugNetworkFaults.delay;
    final fault = DebugNetworkFaults.roll();
    if (delay == Duration.zero && fault == null) {
      handler.next(options);
      return;
    }
    DebugNetworkFaults.registerHit();
    final entry = DebugNetworkInterceptor.entryOf(options);
    if (entry != null) {
      entry.fault = _describe(delay, fault);
      DebugBuffers.network.touch();
    }
    final timeout = options.connectTimeout ?? _defaultTimeout;
    final wait = fault == DebugNetworkFault.timeout && timeout > delay
        ? timeout
        : delay;
    if (wait > Duration.zero) await Future<void>.delayed(wait);
    switch (fault) {
      case null:
        handler.next(options);
      case DebugNetworkFault.offline:
        handler.reject(_offline(options), true);
      case DebugNetworkFault.timeout:
        handler.reject(
          DioException.connectionTimeout(
            timeout: timeout,
            requestOptions: options,
          ),
          true,
        );
      case DebugNetworkFault.brokenBody:
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: '<html><body>Debug panel: broken body</body></html>',
          ),
          true,
        );
      case DebugNetworkFault(:final statusCode):
        final status = statusCode ?? 500;
        handler.reject(
          DioException.badResponse(
            statusCode: status,
            requestOptions: options,
            response: Response(
              requestOptions: options,
              statusCode: status,
              statusMessage: 'Debug panel fault',
            ),
          ),
          true,
        );
    }
  }

  DioException _offline(RequestOptions options) {
    final host = options.uri.host;
    return DioException.connectionError(
      requestOptions: options,
      reason: 'Debug panel: no network',
      error: SocketException(
        "Failed host lookup: '$host'",
        osError: const OSError('nodename nor servname provided', 8),
      ),
    );
  }

  String _describe(Duration delay, DebugNetworkFault? fault) => [
    if (delay > Duration.zero) '+${delay.inSeconds} с',
    if (fault != null) fault.label,
  ].join(' · ');
}
