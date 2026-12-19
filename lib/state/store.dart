import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;

import '../data/backend.dart';
import '../data/ops.dart';
import '../net/api.dart';
import '../net/server.dart';

class DeviceConfig {
  DeviceConfig({this.mode = '', this.host = '', this.port = defaultPort, this.key = ''});

  /// '' = not set up, 'main' = keeps the data, 'client' = tablet.
  String mode;
  String host;
  int port;
  String key;

  static File _file(String dir) => File(p.join(dir, 'device.json'));

  static DeviceConfig load(String dir) {
    try {
      final f = _file(dir);
      if (!f.existsSync()) return DeviceConfig();
      final m = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      return DeviceConfig(
        mode: asStr(m['mode']),
        host: asStr(m['host']),
        port: asInt(m['port'], defaultPort),
        key: asStr(m['key']),
      );
    } catch (_) {
      return DeviceConfig();
    }
  }

  void save(String dir) {
    Directory(dir).createSync(recursive: true);
    final f = _file(dir);
    final tmp = File('${f.path}.tmp');
    tmp.writeAsStringSync(jsonEncode({'mode': mode, 'host': host, 'port': port, 'key': key}), flush: true);
    tmp.renameSync(f.path);
  }
}

class Store extends ChangeNotifier {
  Store(this.dataDir) : cfg = DeviceConfig.load(dataDir);

  final String dataDir;
  DeviceConfig cfg;
  Api? api;
  Backend? backend;
  PosServer? server;

  Map<String, dynamic> snap = const {};
  int rev = -1;
  Map<String, dynamic>? me;
  bool online = true;
  bool booting = false;
  String? bootError;
  String? serverError;
  Timer? _poll;
  bool _busy = false;
  DateTime _lastAction = DateTime.now();

  bool get needsSetup => cfg.mode.isEmpty;
  bool get isMain => cfg.mode == 'main';
  bool get ready => snap.isNotEmpty;

  Map<String, dynamic> get settings => (snap['settings'] as Map?)?.cast<String, dynamic>() ?? const {};
  List<Map<String, dynamic>> _list(String k) =>
      ((snap[k] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
  List<Map<String, dynamic>> get categories => _list('categories');
  List<Map<String, dynamic>> get items => _list('items');
  List<Map<String, dynamic>> get tables => _list('tables');
  List<Map<String, dynamic>> get staff => _list('staff');
  List<Map<String, dynamic>> get openOrders => _list('open');
  List<String> get methods => ((settings['methods'] as List?) ?? const ['Cash']).map((e) => e.toString()).toList();

  Map<String, dynamic>? openOrder(int id) {
    for (final o in openOrders) {
      if (asInt(o['id']) == id) return o;
    }
    return null;
  }

  String get role => asStr(me?['role']);
  bool get canPay => payRoles.contains(role);
  bool get isAdmin => role == 'admin';
  Color get accent => Color(asInt(settings['accent'], 0xFFF2B544));

  // ---------- boot ----------
  Future<void> boot() async {
    if (needsSetup) return;
    booting = true;
    bootError = null;
    notifyListeners();
    try {
      if (isMain) {
        await _startMain();
      } else {
        _startClient();
        await refresh(force: true);
        if (!ready) bootError = 'Main device not reachable. Check Wi-Fi and that the main PC is on.';
      }
    } catch (e) {
      bootError = '$e';
    }
    booting = false;
    notifyListeners();
  }

  Future<void> _startMain() async {
    backend ??= await Backend.open(dataDir);
    server ??= PosServer(backend!);
    if (!server!.running) {
      try {
        await server!.start(port: cfg.port);
        serverError = null;
      } catch (e) {
        serverError = 'Tablets cannot connect: port ${cfg.port} is busy ($e)';
      }
    }
    api = LocalApi(backend!, port: cfg.port);
    await refresh(force: true);
    _startPoll();
  }

  void _startClient() {
    api?.dispose();
    api = RemoteApi(cfg.host, cfg.port, cfg.key);
    _startPoll();
  }

  void _startPoll() {
    _poll?.cancel();
    _poll = Timer.periodic(Duration(milliseconds: isMain ? 1000 : 1500), (_) => refresh());
  }

  Future<void> setupMain({
    required String shopName,
    required String adminName,
    required String pin,
    required bool sample,
  }) async {
    backend ??= await Backend.open(dataDir);
    backend!.ops.setup(shopName: shopName, adminName: adminName, pin: pin, sample: sample);
    cfg
      ..mode = 'main'
      ..port = defaultPort;
    cfg.save(dataDir);
    await _startMain();
    notifyListeners();
  }

  Future<void> setupClient(String host, String code) async {
    final h = host.trim();
    if (h.isEmpty) throw OpError('Enter the main device address');
    final key = await RemoteApi.pair(h, defaultPort, code);
    cfg
      ..mode = 'client'
      ..host = h
      ..port = defaultPort
      ..key = key;
    cfg.save(dataDir);
    _startClient();
    await refresh(force: true);
    notifyListeners();
  }

  /// Tablets only: forget the main device so it can be paired again.
  Future<void> unpair() async {
    _poll?.cancel();
    api?.dispose();
    api = null;
    me = null;
    snap = const {};
    rev = -1;
    cfg = DeviceConfig();
    cfg.save(dataDir);
    notifyListeners();
  }

  // ---------- sync ----------
  Future<void> refresh({bool force = false}) async {
    final a = api;
    if (a == null || _busy) return;
    _busy = true;
    var changed = false;
    try {
      final r = await a.rev();
      if (force || r != rev || !ready) {
        final s = await a.snapshot();
        snap = s;
        rev = asInt(s['rev']);
        changed = true;
      }
      if (!online) {
        online = true;
        changed = true;
      }
    } catch (_) {
      if (online) {
        online = false;
        changed = true;
      }
    } finally {
      _busy = false;
    }
    _autoLogout();
    if (changed) notifyListeners();
  }

  void _autoLogout() {
    // Logged-in staff disappears (removed by admin) -> log out.
    if (me != null && ready && !staff.any((s) => s['id'] == me!['id'])) {
      me = null;
      notifyListeners();
    }
  }

  Future<dynamic> run(String op, [Map<String, dynamic> args = const {}]) async {
    final a = api;
    if (a == null) throw OpError('Not connected');
    _lastAction = DateTime.now();
    final res = await a.call(op, {...args, if (me != null && !args.containsKey('staffId')) 'staffId': me!['id']});
    try {
      final s = await a.snapshot();
      snap = s;
      rev = asInt(s['rev']);
      online = true;
    } catch (_) {}
    notifyListeners();
    return res;
  }

  Future<void> login(String pin) async {
    final a = api;
    if (a == null) throw OpError('Not connected');
    final r = await a.call('login', {'pin': pin});
    me = (r as Map).cast<String, dynamic>();
    _lastAction = DateTime.now();
    notifyListeners();
  }

  void logout() {
    me = null;
    notifyListeners();
  }

  Duration get idle => DateTime.now().difference(_lastAction);
  void touch() => _lastAction = DateTime.now();

  /// Main device only.
  Future<void> restore(String name) async {
    final b = backend;
    if (b == null) throw OpError('Restore only on the main device');
    await b.handle('restore', {'name': name, 'staffId': me?['id']}, local: true);
    me = null;
    await refresh(force: true);
    notifyListeners();
  }

  @override
  void dispose() {
    _poll?.cancel();
    api?.dispose();
    server?.stop();
    backend?.close();
    super.dispose();
  }
}

class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child}) : super(notifier: store);

  /// Rebuilds the caller when the store changes.
  static Store of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// For callbacks: no rebuild dependency.
  static Store read(BuildContext context) => context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
