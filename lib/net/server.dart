import 'dart:convert';
import 'dart:io';

import '../data/backend.dart';
import '../data/ops.dart';

const defaultPort = 8686;

/// Small JSON server on the main device. Tablets on the same Wi-Fi call it.
///   GET  /ping              no key
///   POST /pair {code}       -> {key}
///   GET  /rev               x-key
///   GET  /snapshot          x-key
///   POST /rpc {op, args}    x-key
class PosServer {
  PosServer(this.backend);

  final Backend backend;
  HttpServer? _http;
  final List<int> _pairFails = [];

  bool get running => _http != null;
  int get port => _http?.port ?? 0;

  Future<void> start({int port = defaultPort}) async {
    _http = await HttpServer.bind(InternetAddress.anyIPv4, port);
    _http!.listen((req) {
      _handle(req).catchError((Object _) {});
    });
  }

  Future<void> stop() async {
    await _http?.close(force: true);
    _http = null;
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    final path = req.uri.path;
    try {
      if (req.method == 'GET' && path == '/ping') {
        _send(res, 200, {'app': 'cafe_pos', 'name': backend.ops.settings()['shopName']});
        return;
      }
      if (req.method == 'POST' && path == '/pair') {
        final body = await _body(req);
        final t = now();
        _pairFails.removeWhere((x) => t - x > 60000);
        if (_pairFails.length >= 5) throw OpError('Too many tries. Wait 1 minute.');
        if (asStr(body['code']) != backend.ops.pairCode) {
          _pairFails.add(t);
          throw OpError('Wrong pairing code');
        }
        _send(res, 200, {'key': backend.ops.apiKey, 'name': backend.ops.settings()['shopName']});
        return;
      }
      if (req.headers.value('x-key') != backend.ops.apiKey) {
        await req.drain<void>();
        _send(res, 401, {'error': 'This tablet is not paired. Pair it again.'});
        return;
      }
      if (req.method == 'GET' && path == '/rev') {
        _send(res, 200, {'rev': backend.ops.rev});
        return;
      }
      if (req.method == 'GET' && path == '/snapshot') {
        _send(res, 200, backend.ops.snapshot());
        return;
      }
      if (req.method == 'POST' && path == '/rpc') {
        final body = await _body(req);
        final op = asStr(body['op']);
        final args = (body['args'] as Map? ?? const {}).cast<String, dynamic>();
        final result = await backend.handle(op, args, local: false, port: port);
        _send(res, 200, {'result': result});
        return;
      }
      _send(res, 404, {'error': 'Not found'});
    } on OpError catch (e) {
      _send(res, 400, {'error': e.message});
    } catch (e) {
      _send(res, 500, {'error': 'Main device error: $e'});
    }
  }

  Future<Map<String, dynamic>> _body(HttpRequest req) async {
    final bytes = <int>[];
    await for (final chunk in req) {
      bytes.addAll(chunk);
      if (bytes.length > 2 * 1024 * 1024) throw OpError('Request too large');
    }
    if (bytes.isEmpty) return {};
    final v = jsonDecode(utf8.decode(bytes));
    if (v is! Map) throw OpError('Bad request');
    return v.cast<String, dynamic>();
  }

  void _send(HttpResponse res, int code, Object body) {
    try {
      res.statusCode = code;
      res.headers.contentType = ContentType('application', 'json', charset: 'utf-8');
      res.add(utf8.encode(jsonEncode(body)));
      res.close();
    } catch (_) {}
  }
}
