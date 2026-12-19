import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../data/backend.dart';
import '../data/ops.dart';

/// Same interface for the main device (direct) and tablets (over Wi-Fi).
abstract class Api {
  Future<int> rev();
  Future<Map<String, dynamic>> snapshot();
  Future<dynamic> call(String op, Map<String, dynamic> args);
  void dispose() {}
}

class LocalApi extends Api {
  LocalApi(this.backend, {this.port = 0});
  final Backend backend;
  final int port;

  @override
  Future<int> rev() async => backend.ops.rev;

  @override
  Future<Map<String, dynamic>> snapshot() async => backend.ops.snapshot();

  @override
  Future<dynamic> call(String op, Map<String, dynamic> args) =>
      backend.handle(op, args, local: true, port: port);
}

class RemoteApi extends Api {
  RemoteApi(this.host, this.port, this.key);
  final String host;
  final int port;
  final String key;
  final http.Client _c = http.Client();

  static Uri _u(String host, int port, String path) => Uri.parse('http://$host:$port$path');

  static dynamic _decode(http.Response r) {
    dynamic body;
    try {
      body = jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      throw OpError('Main device sent a bad reply (${r.statusCode})');
    }
    if (r.statusCode != 200) {
      throw OpError(body is Map && body['error'] != null ? body['error'].toString() : 'Error ${r.statusCode}');
    }
    return body;
  }

  static Future<T> _net<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on OpError {
      rethrow;
    } on TimeoutException {
      throw OpError('Main device not reachable (timeout)');
    } on SocketException {
      throw OpError('Main device not reachable. Check Wi-Fi and the main PC.');
    } on http.ClientException {
      throw OpError('Main device not reachable');
    }
  }

  /// Exchanges the 6-digit code shown on the main device for an access key.
  static Future<String> pair(String host, int port, String code) => _net(() async {
        final r = await http
            .post(_u(host, port, '/pair'),
                headers: {'content-type': 'application/json'}, body: jsonEncode({'code': code.trim()}))
            .timeout(const Duration(seconds: 6));
        final body = _decode(r) as Map;
        return body['key'].toString();
      });

  Map<String, String> get _h => {'x-key': key, 'content-type': 'application/json'};

  @override
  Future<int> rev() => _net(() async {
        final r = await _c.get(_u(host, port, '/rev'), headers: _h).timeout(const Duration(seconds: 4));
        return asInt((_decode(r) as Map)['rev']);
      });

  @override
  Future<Map<String, dynamic>> snapshot() => _net(() async {
        final r = await _c.get(_u(host, port, '/snapshot'), headers: _h).timeout(const Duration(seconds: 10));
        return (_decode(r) as Map).cast<String, dynamic>();
      });

  @override
  Future<dynamic> call(String op, Map<String, dynamic> args) => _net(() async {
        final r = await _c
            .post(_u(host, port, '/rpc'), headers: _h, body: jsonEncode({'op': op, 'args': args}))
            .timeout(const Duration(seconds: 20));
        return (_decode(r) as Map)['result'];
      });

  @override
  void dispose() => _c.close();
}
