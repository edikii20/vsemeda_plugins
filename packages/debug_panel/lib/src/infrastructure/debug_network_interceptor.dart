import 'package:debug_panel/src/gate.dart';
import 'package:debug_panel/src/infrastructure/debug_buffers.dart';
import 'package:dio/dio.dart';

/// Dio-интерсептор, который сохраняет последние 100 запросов в
/// [DebugBuffers.network]. Идентифицирует пары request→response через
/// `RequestOptions.extra['__debug_entry__']`.
class DebugNetworkInterceptor extends Interceptor {
  static const _key = '__debug_entry__';
  static const labelKey = '__debug_label__';

  static NetworkEntry? entryOf(RequestOptions options) {
    final entry = options.extra[_key];
    return entry is NetworkEntry ? entry : null;
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (DebugPanelGate.isEnabled) {
      final entry = NetworkEntry(
        startedAt: DateTime.now(),
        method: options.method,
        url: _composeUrl(options),
        label: options.extra[labelKey] as String?,
        requestHeaders: Map<String, dynamic>.from(options.headers),
        requestBody: options.data,
        queryParams: options.queryParameters.isEmpty
            ? null
            : Map<String, dynamic>.from(options.queryParameters),
      );
      options.extra[_key] = entry;
      DebugBuffers.network.add(entry);
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final entry = response.requestOptions.extra[_key];
    if (entry is NetworkEntry) {
      entry
        ..statusCode = response.statusCode
        ..statusMessage = response.statusMessage
        ..responseHeaders = _flattenHeaders(response.headers)
        ..responseBody = response.data
        ..duration = DateTime.now().difference(entry.startedAt);
      // notify listeners — буфер уже содержит entry, но мы хотим перерисовку
      DebugBuffers.network.touch();
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final entry = err.requestOptions.extra[_key];
    if (entry is NetworkEntry) {
      entry
        ..statusCode = err.response?.statusCode
        ..statusMessage = err.response?.statusMessage
        ..responseHeaders = err.response == null
            ? null
            : _flattenHeaders(err.response!.headers)
        ..responseBody = err.response?.data
        ..errorType = err.type.name
        ..errorMessage = err.message ?? err.toString()
        ..duration = DateTime.now().difference(entry.startedAt);
      DebugBuffers.network.touch();
    }
    handler.next(err);
  }

  String _composeUrl(RequestOptions options) {
    final base = options.baseUrl.endsWith('/')
        ? options.baseUrl.substring(0, options.baseUrl.length - 1)
        : options.baseUrl;
    final path = options.path.startsWith('/')
        ? options.path
        : '/${options.path}';
    return '$base$path';
  }

  Map<String, dynamic> _flattenHeaders(Headers h) {
    final out = <String, dynamic>{};
    h.forEach((name, values) {
      out[name] = values.length == 1 ? values.first : values;
    });
    return out;
  }
}
