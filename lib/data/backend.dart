import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../core/money.dart';
import '../print/printer.dart';
import '../print/tickets.dart';
import 'db.dart';
import 'ops.dart';

/// Runs only on the main device: owns the database file, backups and printers.
class Backend {
  Backend._(this.dir, this.db, this.ops);

  final String dir;
  Db db;
  Ops ops;
  final PrintService printer = PrintService();
  Timer? _timer;
  Timer? _first;
  String integrity = 'ok';
  DateTime? lastBackup;

  String get dbPath => p.join(dir, 'cafe_pos.db');
  String get backupDir => p.join(dir, 'backups');

  static Future<Backend> open(String dir) async {
    Directory(dir).createSync(recursive: true);
    final db = Db.open(p.join(dir, 'cafe_pos.db'));
    final b = Backend._(dir, db, Ops(db));
    b.integrity = db.quickCheck();
    b._loadLastBackup();
    b._timer = Timer.periodic(const Duration(minutes: 30), (_) => b.autoBackup());
    b._first = Timer(const Duration(seconds: 20), b.autoBackup);
    return b;
  }

  void close() {
    _timer?.cancel();
    _first?.cancel();
    db.close();
  }

  // ---------- backups ----------
  List<File> _files(String folder) {
    final d = Directory(folder);
    if (!d.existsSync()) return [];
    final list = d
        .listSync()
        .whereType<File>()
        .where((f) => p.basename(f.path).startsWith('pos-') && f.path.endsWith('.db'))
        .toList();
    list.sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path)));
    return list;
  }

  void _loadLastBackup() {
    final f = _files(backupDir);
    if (f.isNotEmpty) lastBackup = f.first.lastModifiedSync();
  }

  void _rotate(String folder) {
    final keep = asInt(ops.settings()['keepBackups'], 30);
    final f = _files(folder);
    for (final old in f.skip(keep)) {
      try {
        old.deleteSync();
      } catch (_) {}
    }
  }

  void autoBackup() {
    try {
      if (!ops.isSetUp) return;
      final last = lastBackup;
      if (last == null || DateTime.now().difference(last).inHours >= 12) backupNow();
    } catch (_) {}
  }

  Map<String, dynamic> backupNow() {
    Directory(backupDir).createSync(recursive: true);
    final n = DateTime.now();
    final stamp = '${n.year}${two(n.month)}${two(n.day)}-${two(n.hour)}${two(n.minute)}${two(n.second)}'
        '${n.millisecond.toString().padLeft(3, '0')}';
    final file = p.join(backupDir, 'pos-$stamp.db');
    db.optimize();
    db.backupTo(file);
    lastBackup = n;
    _rotate(backupDir);
    String? copyError;
    final second = asStr(ops.settings()['backupDir2']);
    if (second.isNotEmpty) {
      try {
        Directory(second).createSync(recursive: true);
        File(file).copySync(p.join(second, p.basename(file)));
        _rotate(second);
      } catch (e) {
        copyError = 'Second folder: $e';
      }
    }
    return {'file': p.basename(file), 'copyError': copyError};
  }

  List<Map<String, dynamic>> listBackups() => _files(backupDir)
      .map((f) => {
            'name': p.basename(f.path),
            'size': f.lengthSync(),
            'at': f.lastModifiedSync().millisecondsSinceEpoch,
          })
      .toList();

  /// Replaces the live database with a backup. A safety backup is made first.
  Future<void> restore(String name) async {
    final src = p.join(backupDir, p.basename(name));
    if (!File(src).existsSync()) throw OpError('Backup not found');
    final test = sqlite3.open(src, mode: OpenMode.readOnly);
    try {
      final ok = test.select('PRAGMA quick_check').first.values.first.toString();
      if (ok != 'ok') throw OpError('This backup file is damaged');
      if (test.userVersion > Db.schemaVersion) throw OpError('This backup is from a newer app version');
    } finally {
      test.dispose();
    }
    final oldRev = ops.rev;
    // Copy first: the safety backup below may rotate out the chosen file.
    final staged = File('$dbPath.restore');
    File(src).copySync(staged.path);
    backupNow();
    db.close();
    for (final ext in const ['-wal', '-shm']) {
      final f = File('$dbPath$ext');
      if (f.existsSync()) f.deleteSync();
    }
    staged.copySync(dbPath);
    staged.deleteSync();
    db = Db.open(dbPath);
    ops = Ops(db);
    integrity = db.quickCheck();
    ops.setRev(oldRev + 1);
  }

  // ---------- printing ----------
  Future<String?> _tryPrint(Future<void> Function() job) async {
    try {
      await job();
      return null;
    } catch (e) {
      return 'Printer: $e';
    }
  }

  Future<List<String>> localIps() async {
    try {
      final list = await NetworkInterface.list(type: InternetAddressType.IPv4);
      return [
        for (final i in list)
          for (final a in i.addresses)
            if (!a.isLoopback) a.address
      ];
    } catch (_) {
      return [];
    }
  }

  /// Every request from this device or a tablet comes through here.
  Future<dynamic> handle(String op, Map<String, dynamic> a, {bool local = false, int port = 0}) async {
    switch (op) {
      case 'backupNow':
        {
          ops.who(a, adminOnly);
          return backupNow();
        }
      case 'backupInfo':
        {
          ops.who(a, adminOnly);
          return {
            'dbPath': dbPath,
            'backupDir': backupDir,
            'integrity': integrity,
            'last': lastBackup?.millisecondsSinceEpoch,
            'files': listBackups(),
          };
        }
      case 'restore':
        {
          if (!local) throw OpError('Restore only on the main device');
          ops.who(a, adminOnly);
          await restore(asStr(a['name']));
          return {'ok': true};
        }
      case 'pairInfo':
        {
          ops.who(a, adminOnly);
          return {'code': ops.pairCode, 'port': port, 'ips': await localIps()};
        }
      case 'regenPair':
        {
          ops.who(a, adminOnly);
          return {'code': ops.regenPair()};
        }
      case 'printTest':
        {
          ops.who(a, adminOnly);
          final s = ops.settings();
          final target = asStr(a['target']) == 'kitchen' ? asStr(s['kitchenPrinter']) : asStr(s['receiptPrinter']);
          if (target.isEmpty) throw OpError('Printer address is empty');
          final err = await _tryPrint(() => printer.send(target, testLines(s), paperMm: asInt(s['paperWidth'], 80)));
          if (err != null) throw OpError(err);
          return {'ok': true};
        }
      case 'reprint':
        {
          ops.who(a, payRoles);
          final o = ops.order(asInt(a['orderId']));
          final s = ops.settings();
          final target = asStr(s['receiptPrinter']);
          if (target.isEmpty) throw OpError('Receipt printer is not set');
          final err = await _tryPrint(
              () => printer.send(target, receiptLines(o, s, copy: true), paperMm: asInt(s['paperWidth'], 80)));
          if (err != null) throw OpError(err);
          return {'ok': true};
        }
      case 'printBill':
        {
          ops.who(a);
          final o = ops.order(asInt(a['orderId']));
          final s = ops.settings();
          o.addAll(ops.totalsFor(o, s).toJson());
          final target = asStr(s['receiptPrinter']);
          if (target.isEmpty) throw OpError('Receipt printer is not set');
          final err =
              await _tryPrint(() => printer.send(target, billLines(o, s), paperMm: asInt(s['paperWidth'], 80)));
          if (err != null) throw OpError(err);
          return {'ok': true};
        }
    }

    final result = ops.call(op, a);

    if (op == 'sendKitchen' && result is Map<String, dynamic>) {
      final s = ops.settings();
      final rows = (result['ticket'] as List).cast<Map<String, dynamic>>();
      final target = asStr(s['kitchenPrinter']);
      if (rows.isNotEmpty && target.isNotEmpty && s['autoPrintKitchen'] == true) {
        final header = (result['header'] as Map).cast<String, dynamic>();
        result['printError'] = await _tryPrint(
            () => printer.send(target, kitchenLines(header, rows), paperMm: asInt(s['paperWidth'], 80)));
      }
    }

    if (op == 'pay' && result is Map<String, dynamic>) {
      final s = ops.settings();
      final target = asStr(s['receiptPrinter']);
      if (target.isNotEmpty && s['autoPrintReceipt'] == true) {
        final drawer = s['openDrawer'] == true && result['method'] == cashMethod;
        result['printError'] = await _tryPrint(() => printer.send(target, receiptLines(result, s),
            paperMm: asInt(s['paperWidth'], 80), openDrawer: drawer));
      }
    }

    return result;
  }
}
