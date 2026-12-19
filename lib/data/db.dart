import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

/// Thin wrapper over SQLite.
/// - WAL mode: safe against power cuts, readers never block the writer.
/// - Schema versions use PRAGMA user_version; migrations only ever add.
/// - Backups use VACUUM INTO, which makes a clean copy while the app runs.
class Db {
  Db._(this.raw, this.path);

  Database raw;
  final String? path;

  static int get schemaVersion => _migrations.length;

  static Db open(String path) {
    final db = Db._(sqlite3.open(path), path);
    db._init();
    return db;
  }

  static Db memory() {
    final db = Db._(sqlite3.openInMemory(), null);
    db._init();
    return db;
  }

  void _init() {
    raw.execute('PRAGMA journal_mode=WAL;');
    raw.execute('PRAGMA synchronous=NORMAL;');
    raw.execute('PRAGMA foreign_keys=ON;');
    raw.execute('PRAGMA busy_timeout=5000;');
    _migrate();
  }

  void _migrate() {
    final from = raw.userVersion;
    if (from > _migrations.length) {
      throw StateError('Database was made by a newer app version. Please update the app.');
    }
    for (var i = from; i < _migrations.length; i++) {
      raw.execute('BEGIN IMMEDIATE');
      try {
        raw.execute(_migrations[i]);
        raw.userVersion = i + 1;
        raw.execute('COMMIT');
      } catch (_) {
        raw.execute('ROLLBACK');
        rethrow;
      }
    }
  }

  List<Map<String, dynamic>> q(String sql, [List<Object?> params = const []]) {
    return raw.select(sql, params).map((r) => Map<String, dynamic>.from(r)).toList();
  }

  void x(String sql, [List<Object?> params = const []]) => raw.execute(sql, params);

  int insert(String sql, [List<Object?> params = const []]) {
    raw.execute(sql, params);
    return raw.lastInsertRowId;
  }

  bool _inTx = false;

  /// Runs [fn] in one transaction. Nested calls join the outer one.
  T tx<T>(T Function() fn) {
    if (_inTx) return fn();
    raw.execute('BEGIN IMMEDIATE');
    _inTx = true;
    try {
      final r = fn();
      raw.execute('COMMIT');
      return r;
    } catch (_) {
      raw.execute('ROLLBACK');
      rethrow;
    } finally {
      _inTx = false;
    }
  }

  String quickCheck() {
    final r = raw.select('PRAGMA quick_check');
    return r.isEmpty ? 'unknown' : r.first.values.first.toString();
  }

  /// Consistent copy of the live database into [file].
  void backupTo(String file) {
    final f = File(file);
    if (f.existsSync()) f.deleteSync();
    raw.execute("VACUUM INTO '${file.replaceAll("'", "''")}'");
  }

  void optimize() {
    try {
      raw.execute('PRAGMA optimize;');
    } catch (_) {}
  }

  void close() => raw.dispose();
}

const _migrations = <String>[
  // v1
  '''
CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE staff(
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  role TEXT NOT NULL,
  pin_hash TEXT NOT NULL,
  active INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE categories(
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  sort INTEGER NOT NULL DEFAULT 0,
  active INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE items(
  id INTEGER PRIMARY KEY,
  category_id INTEGER REFERENCES categories(id),
  name TEXT NOT NULL,
  price INTEGER NOT NULL,
  cost INTEGER NOT NULL DEFAULT 0,
  sort INTEGER NOT NULL DEFAULT 0,
  active INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE dining_tables(
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  area TEXT NOT NULL DEFAULT '',
  seats INTEGER NOT NULL DEFAULT 4,
  sort INTEGER NOT NULL DEFAULT 0,
  active INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE orders(
  id INTEGER PRIMARY KEY,
  no INTEGER NOT NULL,
  table_id INTEGER REFERENCES dining_tables(id),
  type TEXT NOT NULL,
  guests INTEGER NOT NULL DEFAULT 1,
  status TEXT NOT NULL,
  staff_id INTEGER,
  created_at INTEGER NOT NULL,
  sent_at INTEGER,
  paid_at INTEGER,
  subtotal INTEGER NOT NULL DEFAULT 0,
  discount INTEGER NOT NULL DEFAULT 0,
  service INTEGER NOT NULL DEFAULT 0,
  tax INTEGER NOT NULL DEFAULT 0,
  total INTEGER NOT NULL DEFAULT 0,
  method TEXT,
  received INTEGER,
  change_due INTEGER,
  paid_by INTEGER,
  note TEXT NOT NULL DEFAULT ''
);
CREATE TABLE order_lines(
  id INTEGER PRIMARY KEY,
  order_id INTEGER NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  item_id INTEGER,
  name TEXT NOT NULL,
  price INTEGER NOT NULL,
  cost INTEGER NOT NULL DEFAULT 0,
  qty INTEGER NOT NULL,
  sent_qty INTEGER NOT NULL DEFAULT 0,
  note TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL
);
CREATE TABLE audit(
  id INTEGER PRIMARY KEY,
  at INTEGER NOT NULL,
  staff_id INTEGER,
  action TEXT NOT NULL,
  detail TEXT NOT NULL DEFAULT ''
);
CREATE INDEX idx_orders_status ON orders(status);
CREATE INDEX idx_orders_paid ON orders(paid_at);
CREATE INDEX idx_orders_table ON orders(table_id);
CREATE INDEX idx_lines_order ON order_lines(order_id);
CREATE INDEX idx_audit_at ON audit(at);
''',
];
