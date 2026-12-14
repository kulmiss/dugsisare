import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Answers Dio requests from a table of handlers, so tests never use the network.
class FakeApi implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final Map<String, (int, Object?) Function(RequestOptions)> handlers = {};

  void on(
    String method,
    String path,
    (int, Object?) Function(RequestOptions) h,
  ) => handlers['$method $path'] = h;

  Dio dio() =>
      Dio(BaseOptions(baseUrl: 'https://api.test/api/v1'))
        ..httpClientAdapter = this;

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    requests.add(o);
    final h = handlers['${o.method} ${o.path}'];
    if (h == null) {
      throw DioException.connectionError(
        requestOptions: o,
        reason: 'offline (no fake for ${o.method} ${o.path})',
      );
    }
    final (status, data) = h(o);
    if (data is List<int>) {
      return ResponseBody.fromBytes(
        data,
        status,
        headers: {
          'content-type': ['application/octet-stream'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
