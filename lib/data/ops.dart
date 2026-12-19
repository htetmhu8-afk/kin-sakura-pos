import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../core/money.dart';
import 'db.dart';

class OpError implements Exception {
  OpError(this.message);
  final String message;
  @override
  String toString() => message;
}

const roles = ['admin', 'cashier', 'waiter'];
const payRoles = {'admin', 'cashier'};
const adminOnly = {'admin'};
const cashMethod = 'Cash';

const Map<String, Object> defaultSettings = {
  'shopName': 'My Café',
  'address': '',
  'phone': '',
  'receiptFooter': 'ကျေးဇူးတင်ပါသည်',
  'servicePct': 5,
  'taxPct': 5,
  'serviceOnTakeaway': false,
  'roundTo': 1,
  'methods': ['Cash', 'KBZPay', 'WavePay', 'AYA Pay', 'MMQR', 'Card'],
  'quickNotes': ['အစပ်လျှော့', 'အစပ်များ', 'ချိုဆိမ့်', 'ရေခဲမပါ', 'ပါဆယ်'],
  'receiptPrinter': '',
  'kitchenPrinter': '',
  'paperWidth': 80,
  'autoPrintKitchen': true,
  'autoPrintReceipt': true,
  'openDrawer': true,
  'backupDir2': '',
  'keepBackups': 30,
  'accent': 0xFFF2B544,
};

int now() => DateTime.now().millisecondsSinceEpoch;

int asInt(Object? v, [int d = 0]) {
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim()) ?? d;
  return d;
}

double asNum(Object? v, [double d = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.trim()) ?? d;
  return d;
}

String asStr(Object? v) => v == null ? '' : v.toString().trim();

/// All business rules live here. Both the main device (directly) and the
/// tablets (through the LAN server) go through this one class.
class Ops {
  Ops(this.db);

  final Db db;
  final List<int> _loginFails = [];
  static final _rnd = Random.secure();

  // ---------- meta ----------
  String? meta(String k) {
    final r = db.q('SELECT value FROM meta WHERE key=?', [k]);
    return r.isEmpty ? null : r.first['value'] as String;
  }

  void setMeta(String k, String v) => db.x(
      'INSERT INTO meta(key,value) VALUES(?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value',
      [k, v]);

  int get rev => asInt(meta('rev'));
  void bump() => setMeta('rev', '${rev + 1}');
  void setRev(int v) => setMeta('rev', '$v');

  bool get isSetUp => asInt(db.q('SELECT COUNT(*) AS n FROM staff').first['n']) > 0;

  String _hex(int bytes) =>
      List.generate(bytes, (_) => _rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  String _digits(int n) => List.generate(n, (_) => _rnd.nextInt(10)).join();

  String get apiKey {
    var k = meta('api_key');
    if (k == null) {
      k = _hex(24);
      setMeta('api_key', k);
    }
    return k;
  }

  String get pairCode {
    var c = meta('pair_code');
    if (c == null) {
      c = _digits(6);
      setMeta('pair_code', c);
    }
    return c;
  }

  /// New pairing code AND new key: every paired tablet must pair again.
  String regenPair() {
    final c = _digits(6);
    setMeta('pair_code', c);
    setMeta('api_key', _hex(24));
    return c;
  }

  String hashPin(String pin) {
    var salt = meta('salt');
    if (salt == null) {
      salt = _hex(16);
      setMeta('salt', salt);
    }
    return sha256.convert(utf8.encode('$salt:$pin')).toString();
  }

  void _checkPin(String pin) {
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) throw OpError('PIN must be 4–6 digits');
  }

  Map<String, dynamic> settings() {
    final m = <String, dynamic>{...defaultSettings};
    final raw = meta('settings');
    if (raw != null) {
      try {
        final s = jsonDecode(raw) as Map<String, dynamic>;
        for (final k in s.keys) {
          if (m.containsKey(k)) m[k] = s[k];
        }
      } catch (_) {}
    }
    return m;
  }

  void _audit(Object? staffId, String action, String detail) => db.x(
      'INSERT INTO audit(at,staff_id,action,detail) VALUES(?,?,?,?)', [now(), staffId, action, detail]);

  /// Checks the logged-in staff member (and role when [allowed] is given).
  Map<String, dynamic> who(Map<String, dynamic> a, [Set<String>? allowed]) {
    final r = db.q('SELECT id,name,role FROM staff WHERE id=? AND active=1', [asInt(a['staffId'], -1)]);
    if (r.isEmpty) throw OpError('Please log in again');
    if (allowed != null && !allowed.contains(r.first['role'])) {
      throw OpError('Not allowed for ${r.first['role']}');
    }
    return r.first;
  }

  // ---------- setup ----------
  void setup({required String shopName, required String adminName, required String pin, bool sample = false}) {
    if (isSetUp) return;
    _checkPin(pin);
    db.tx(() {
      final s = settings();
      s['shopName'] = shopName.trim().isEmpty ? 'My Café' : shopName.trim();
      setMeta('settings', jsonEncode(s));
      db.x('INSERT INTO staff(name,role,pin_hash) VALUES(?,?,?)',
          [adminName.trim().isEmpty ? 'Admin' : adminName.trim(), 'admin', hashPin(pin)]);
      if (sample) _sample();
      apiKey;
      pairCode;
      bump();
    });
  }

  void _sample() {
    final cats = {'ခေါက်ဆွဲ': 1, 'ထမင်း': 2, 'အသုပ်': 3, 'အချိုရည်': 4, 'အချိုပွဲ': 5};
    final ids = <String, int>{};
    cats.forEach((n, s) => ids[n] = db.insert('INSERT INTO categories(name,sort) VALUES(?,?)', [n, s]));
    const items = [
      ['ခေါက်ဆွဲ', 'မုန့်ဟင်းခါး', 3500, 1250],
      ['ခေါက်ဆွဲ', 'ရှမ်းခေါက်ဆွဲ', 4000, 1500],
      ['ခေါက်ဆွဲ', 'ကြာဇံချက်', 4500, 1900],
      ['ခေါက်ဆွဲ', 'အုန်းနို့ခေါက်ဆွဲ', 4000, 1650],
      ['ထမင်း', 'ထမင်းကြော်', 5000, 2100],
      ['ထမင်း', 'ကော်ပြန့်ကြော်', 3000, 1350],
      ['အသုပ်', 'လက်ဖက်သုပ်', 3500, 1400],
      ['အသုပ်', 'နန်းကြီးသုပ်', 3500, 1300],
      ['အချိုရည်', 'လက်ဖက်ရည်', 1500, 450],
      ['အချိုရည်', 'ကော်ဖီ', 1500, 500],
      ['အချိုပွဲ', 'ထိုးမုန့်', 2500, 900],
      ['အချိုပွဲ', 'ဖာလူဒါ', 3500, 1700],
    ];
    var sort = 0;
    for (final it in items) {
      db.x('INSERT INTO items(category_id,name,price,cost,sort) VALUES(?,?,?,?,?)',
          [ids[it[0]], it[1], it[2], it[3], sort++]);
    }
    for (var i = 1; i <= 12; i++) {
      db.x('INSERT INTO dining_tables(name,area,seats,sort) VALUES(?,?,?,?)',
          ['T-${two(i)}', i <= 8 ? 'Indoor' : 'Outdoor', i % 3 == 0 ? 6 : 4, i]);
    }
  }

  // ---------- read ----------
  Map<String, dynamic> snapshot() => {
        'rev': rev,
        'settings': settings(),
        'categories': db.q('SELECT id,name,sort FROM categories WHERE active=1 ORDER BY sort,name'),
        'items': db.q(
            'SELECT i.id,i.category_id,i.name,i.price,i.cost,i.sort FROM items i LEFT JOIN categories c ON c.id=i.category_id '
            'WHERE i.active=1 AND (c.active=1 OR c.id IS NULL) ORDER BY i.sort,i.name'),
        'tables': db.q('SELECT id,name,area,seats,sort FROM dining_tables WHERE active=1 ORDER BY sort,name'),
        'staff': db.q('SELECT id,name,role FROM staff WHERE active=1 ORDER BY name'),
        'open': openOrders(),
      };

  Totals totalsFor(Map<String, dynamic> o, Map<String, dynamic> s) {
    final lines = (o['lines'] as List).cast<Map<String, dynamic>>();
    final sub = lines.fold<int>(0, (t, l) => t + asInt(l['price']) * asInt(l['qty']));
    return calcTotals(
      subtotal: sub,
      discount: asInt(o['discount']),
      servicePct: asNum(s['servicePct']),
      taxPct: asNum(s['taxPct']),
      roundTo: asInt(s['roundTo'], 1),
      noService: o['type'] == 'take' && s['serviceOnTakeaway'] != true,
    );
  }

  List<Map<String, dynamic>> openOrders() {
    final s = settings();
    final list = db.q(
        "SELECT o.*, t.name AS table_name FROM orders o LEFT JOIN dining_tables t ON t.id=o.table_id "
        "WHERE o.status='open' ORDER BY o.id");
    final lines = db.q(
        "SELECT l.* FROM order_lines l JOIN orders o ON o.id=l.order_id WHERE o.status='open' ORDER BY l.id");
    final by = <int, List<Map<String, dynamic>>>{};
    for (final l in lines) {
      by.putIfAbsent(asInt(l['order_id']), () => []).add(l);
    }
    for (final o in list) {
      o['lines'] = by[asInt(o['id'])] ?? <Map<String, dynamic>>[];
      o.addAll(totalsFor(o, s).toJson());
    }
    return list;
  }

  Map<String, dynamic> order(int id) {
    final r = db.q(
        'SELECT o.*, t.name AS table_name, s.name AS staff_name FROM orders o '
        'LEFT JOIN dining_tables t ON t.id=o.table_id LEFT JOIN staff s ON s.id=o.staff_id WHERE o.id=?',
        [id]);
    if (r.isEmpty) throw OpError('Order not found');
    final o = r.first;
    o['lines'] = db.q('SELECT * FROM order_lines WHERE order_id=? ORDER BY id', [id]);
    return o;
  }

  Map<String, dynamic> _open(int id) {
    final o = order(id);
    if (o['status'] != 'open') throw OpError('This order is already closed');
    return o;
  }

  // ---------- auth ----------
  Map<String, dynamic> login(Map<String, dynamic> a) {
    final t = now();
    _loginFails.removeWhere((x) => t - x > 60000);
    if (_loginFails.length >= 5) throw OpError('Too many wrong PINs. Wait 1 minute.');
    final r = db.q('SELECT id,name,role FROM staff WHERE active=1 AND pin_hash=?', [hashPin(asStr(a['pin']))]);
    if (r.isEmpty) {
      _loginFails.add(t);
      throw OpError('Wrong PIN');
    }
    _loginFails.clear();
    _audit(r.first['id'], 'login', '');
    return r.first;
  }

  // ---------- orders ----------
  Map<String, dynamic> openOrder(Map<String, dynamic> a) {
    final w = who(a);
    final tableId = a['tableId'] == null ? null : asInt(a['tableId']);
    return db.tx<Map<String, dynamic>>(() {
      if (tableId != null) {
        if (db.q('SELECT id FROM dining_tables WHERE id=? AND active=1', [tableId]).isEmpty) {
          throw OpError('Table not found');
        }
        final ex = db.q("SELECT id FROM orders WHERE table_id=? AND status='open'", [tableId]);
        if (ex.isNotEmpty) return <String, dynamic>{'id': ex.first['id']};
      }
      final no = asInt(meta('order_seq')) + 1;
      setMeta('order_seq', '$no');
      final id = db.insert(
          'INSERT INTO orders(no,table_id,type,guests,status,staff_id,created_at) VALUES(?,?,?,?,?,?,?)',
          [no, tableId, tableId == null ? 'take' : 'dine', max(1, asInt(a['guests'], 1)), 'open', w['id'], now()]);
      bump();
      return <String, dynamic>{'id': id};
    });
  }

  Map<String, dynamic> addLine(Map<String, dynamic> a) {
    who(a);
    final orderId = asInt(a['orderId']);
    final itemId = asInt(a['itemId']);
    final qty = max(1, asInt(a['qty'], 1));
    final note = asStr(a['note']);
    return db.tx<Map<String, dynamic>>(() {
      _open(orderId);
      final it = db.q('SELECT * FROM items WHERE id=? AND active=1', [itemId]);
      if (it.isEmpty) throw OpError('Item not found');
      final ex = db.q(
          'SELECT id FROM order_lines WHERE order_id=? AND item_id=? AND note=? AND sent_qty=0 AND qty>0',
          [orderId, itemId, note]);
      if (ex.isNotEmpty) {
        db.x('UPDATE order_lines SET qty=qty+? WHERE id=?', [qty, ex.first['id']]);
      } else {
        db.x('INSERT INTO order_lines(order_id,item_id,name,price,cost,qty,note,created_at) VALUES(?,?,?,?,?,?,?,?)',
            [orderId, itemId, it.first['name'], it.first['price'], it.first['cost'], qty, note, now()]);
      }
      bump();
      return <String, dynamic>{'ok': true};
    });
  }

  Map<String, dynamic> _line(int lineId) {
    final r = db.q(
        'SELECT l.*, o.status AS order_status FROM order_lines l JOIN orders o ON o.id=l.order_id WHERE l.id=?',
        [lineId]);
    if (r.isEmpty) throw OpError('Item not found');
    if (r.first['order_status'] != 'open') throw OpError('This order is already closed');
    return r.first;
  }

  Map<String, dynamic> setLineQty(Map<String, dynamic> a) {
    final w = who(a);
    final lineId = asInt(a['lineId']);
    final qty = max(0, asInt(a['qty']));
    return db.tx<Map<String, dynamic>>(() {
      final l = _line(lineId);
      final sent = asInt(l['sent_qty']);
      if (qty < sent) {
        if (!payRoles.contains(w['role'])) {
          throw OpError('Only cashier or admin can cancel items already sent to kitchen');
        }
        _audit(w['id'], 'cancel_item', '${l['name']} $sent→$qty');
      }
      if (qty == 0 && sent == 0) {
        db.x('DELETE FROM order_lines WHERE id=?', [lineId]);
      } else {
        db.x('UPDATE order_lines SET qty=? WHERE id=?', [qty, lineId]);
      }
      bump();
      return <String, dynamic>{'ok': true};
    });
  }

  Map<String, dynamic> setLineNote(Map<String, dynamic> a) {
    who(a);
    final lineId = asInt(a['lineId']);
    final note = asStr(a['note']);
    return db.tx<Map<String, dynamic>>(() {
      final l = _line(lineId);
      if (asInt(l['sent_qty']) > 0 && note != l['note']) {
        throw OpError('Already sent to kitchen. Add the item again with the new note.');
      }
      db.x('UPDATE order_lines SET note=? WHERE id=?', [note, lineId]);
      bump();
      return <String, dynamic>{'ok': true};
    });
  }

  /// Sends only what changed since the last send. Negative qty = cancel.
  Map<String, dynamic> sendKitchen(Map<String, dynamic> a) {
    final w = who(a);
    final id = asInt(a['orderId']);
    return db.tx<Map<String, dynamic>>(() {
      final o = _open(id);
      final rows = <Map<String, dynamic>>[];
      for (final l in (o['lines'] as List).cast<Map<String, dynamic>>()) {
        final q = asInt(l['qty']);
        final s = asInt(l['sent_qty']);
        if (q != s) {
          rows.add({'name': l['name'], 'qty': q - s, 'note': l['note']});
          db.x('UPDATE order_lines SET sent_qty=? WHERE id=?', [q, l['id']]);
        }
      }
      db.x('DELETE FROM order_lines WHERE order_id=? AND qty=0 AND sent_qty=0', [id]);
      if (rows.isEmpty) return <String, dynamic>{'ticket': <Object>[], 'header': <String, dynamic>{}};
      db.x('UPDATE orders SET sent_at=COALESCE(sent_at, ?) WHERE id=?', [now(), id]);
      bump();
      return <String, dynamic>{
        'ticket': rows,
        'header': {
          'no': o['no'],
          'table': o['table_name'] ?? 'Takeaway',
          'guests': o['guests'],
          'staff': w['name'],
          'at': now(),
        },
      };
    });
  }

  Map<String, dynamic> setGuests(Map<String, dynamic> a) {
    who(a);
    final id = asInt(a['orderId']);
    return db.tx<Map<String, dynamic>>(() {
      _open(id);
      db.x('UPDATE orders SET guests=? WHERE id=?', [max(1, min(99, asInt(a['guests'], 1))), id]);
      bump();
      return <String, dynamic>{'ok': true};
    });
  }

  Map<String, dynamic> setDiscount(Map<String, dynamic> a) {
    final w = who(a, payRoles);
    final id = asInt(a['orderId']);
    final d = max(0, asInt(a['discount']));
    return db.tx<Map<String, dynamic>>(() {
      final o = _open(id);
      db.x('UPDATE orders SET discount=? WHERE id=?', [d, id]);
      _audit(w['id'], 'discount', '#${o['no']} $d');
      bump();
      return <String, dynamic>{'ok': true};
    });
  }

  Map<String, dynamic> moveOrder(Map<String, dynamic> a) {
    who(a);
    final id = asInt(a['orderId']);
    final tableId = asInt(a['tableId']);
    return db.tx<Map<String, dynamic>>(() {
      _open(id);
      if (db.q('SELECT id FROM dining_tables WHERE id=? AND active=1', [tableId]).isEmpty) {
        throw OpError('Table not found');
      }
      if (db.q("SELECT id FROM orders WHERE table_id=? AND status='open' AND id<>?", [tableId, id]).isNotEmpty) {
        throw OpError('That table is busy');
      }
      db.x("UPDATE orders SET table_id=?, type='dine' WHERE id=?", [tableId, id]);
      bump();
      return <String, dynamic>{'ok': true};
    });
  }

  Map<String, dynamic> pay(Map<String, dynamic> a) {
    final w = who(a, payRoles);
    final id = asInt(a['orderId']);
    final s = settings();
    final method = asStr(a['method']);
    final methods = (s['methods'] as List).map((e) => e.toString()).toList();
    if (!methods.contains(method)) throw OpError('Unknown payment method');
    return db.tx<Map<String, dynamic>>(() {
      final o = _open(id);
      if (a.containsKey('discount')) o['discount'] = max(0, asInt(a['discount']));
      final lines = (o['lines'] as List).cast<Map<String, dynamic>>().where((l) => asInt(l['qty']) > 0);
      if (lines.isEmpty) throw OpError('Order is empty');
      final t = totalsFor(o, s);
      var received = t.total;
      if (method == cashMethod) {
        received = asInt(a['received']);
        if (received < t.total) throw OpError('Received amount is less than the total');
      }
      db.x('DELETE FROM order_lines WHERE order_id=? AND qty=0', [id]);
      db.x(
          'UPDATE orders SET status=?, paid_at=?, subtotal=?, discount=?, service=?, tax=?, total=?, '
          'method=?, received=?, change_due=?, paid_by=? WHERE id=?',
          ['paid', now(), t.subtotal, t.discount, t.service, t.tax, t.total, method, received,
            received - t.total, w['id'], id]);
      _audit(w['id'], 'pay', '#${o['no']} $method ${t.total}');
      bump();
      return order(id);
    });
  }

  Map<String, dynamic> voidOrder(Map<String, dynamic> a) {
    final w = who(a, payRoles);
    final id = asInt(a['orderId']);
    final reason = asStr(a['reason']);
    return db.tx<Map<String, dynamic>>(() {
      final o = _open(id);
      db.x("UPDATE orders SET status='void', paid_at=?, note=? WHERE id=?", [now(), reason, id]);
      _audit(w['id'], 'void', '#${o['no']} $reason');
      bump();
      return <String, dynamic>{'ok': true};
    });
  }

  /// Removes an order that was opened but never got any item.
  Map<String, dynamic> discardEmpty(Map<String, dynamic> a) {
    who(a);
    final id = asInt(a['orderId']);
    return db.tx<Map<String, dynamic>>(() {
      final r = db.q("SELECT id FROM orders WHERE id=? AND status='open'", [id]);
      if (r.isEmpty) return <String, dynamic>{'removed': false};
      final n = asInt(db.q('SELECT COUNT(*) AS n FROM order_lines WHERE order_id=? AND (qty>0 OR sent_qty>0)', [id])
          .first['n']);
      if (n > 0) return <String, dynamic>{'removed': false};
      db.x('DELETE FROM order_lines WHERE order_id=?', [id]);
      db.x('DELETE FROM orders WHERE id=?', [id]);
      bump();
      return <String, dynamic>{'removed': true};
    });
  }

  Map<String, dynamic> orderDetail(Map<String, dynamic> a) {
    who(a, payRoles);
    return order(asInt(a['orderId']));
  }

  Map<String, dynamic> history(Map<String, dynamic> a) {
    final w = who(a, payRoles);
    final d = DateTime.tryParse(asStr(a['day'])) ?? DateTime.now();
    final start = DateTime(d.year, d.month, d.day).millisecondsSinceEpoch;
    final end = DateTime(d.year, d.month, d.day + 1).millisecondsSinceEpoch;
    final orders = db.q(
        "SELECT o.id,o.no,o.type,o.guests,o.status,o.created_at,o.paid_at,o.total,o.discount,o.method,o.note,"
        "t.name AS table_name FROM orders o LEFT JOIN dining_tables t ON t.id=o.table_id "
        "WHERE o.status IN ('paid','void') AND o.paid_at>=? AND o.paid_at<? ORDER BY o.paid_at DESC",
        [start, end]);
    var sales = 0, count = 0, voids = 0, disc = 0;
    final byMethod = <String, int>{};
    for (final o in orders) {
      if (o['status'] == 'paid') {
        count++;
        sales += asInt(o['total']);
        disc += asInt(o['discount']);
        final m = asStr(o['method']);
        byMethod[m] = (byMethod[m] ?? 0) + asInt(o['total']);
      } else {
        voids++;
      }
    }
    final summary = <String, dynamic>{
      'sales': sales,
      'count': count,
      'voids': voids,
      'discount': disc,
      'byMethod': byMethod,
    };
    if (w['role'] == 'admin') {
      final cost = asInt(db.q(
          "SELECT COALESCE(SUM(l.cost*l.qty),0) AS c FROM order_lines l JOIN orders o ON o.id=l.order_id "
          "WHERE o.status='paid' AND o.paid_at>=? AND o.paid_at<?",
          [start, end]).first['c']);
      final net = asInt(db.q(
          "SELECT COALESCE(SUM(subtotal-discount),0) AS s FROM orders WHERE status='paid' AND paid_at>=? AND paid_at<?",
          [start, end]).first['s']);
      summary['cost'] = cost;
      summary['grossProfit'] = net - cost;
    }
    return {'day': ymd(d), 'orders': orders, 'summary': summary};
  }

  // ---------- admin ----------
  Map<String, dynamic> saveSettings(Map<String, dynamic> a) {
    who(a, adminOnly);
    final cur = settings();
    final patch = (a['settings'] as Map? ?? const {}).cast<String, dynamic>();
    for (final k in patch.keys) {
      if (defaultSettings.containsKey(k)) cur[k] = patch[k];
    }
    cur['shopName'] = asStr(cur['shopName']).isEmpty ? 'My Café' : asStr(cur['shopName']);
    cur['servicePct'] = asNum(cur['servicePct']).clamp(0, 50);
    cur['taxPct'] = asNum(cur['taxPct']).clamp(0, 50);
    final r = asInt(cur['roundTo'], 1);
    cur['roundTo'] = const [1, 10, 50, 100].contains(r) ? r : 1;
    final methods = (cur['methods'] as List? ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    methods.remove(cashMethod);
    methods.insert(0, cashMethod);
    cur['methods'] = methods;
    cur['quickNotes'] = (cur['quickNotes'] as List? ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    cur['paperWidth'] = asInt(cur['paperWidth']) == 58 ? 58 : 80;
    cur['keepBackups'] = asInt(cur['keepBackups'], 30).clamp(3, 365);
    cur['accent'] = asInt(cur['accent'], 0xFFF2B544);
    for (final k in const ['serviceOnTakeaway', 'autoPrintKitchen', 'autoPrintReceipt', 'openDrawer']) {
      cur[k] = cur[k] == true;
    }
    for (final k in const ['address', 'phone', 'receiptFooter', 'receiptPrinter', 'kitchenPrinter', 'backupDir2']) {
      cur[k] = asStr(cur[k]);
    }
    setMeta('settings', jsonEncode(cur));
    bump();
    return cur;
  }

  Map<String, dynamic> saveCategory(Map<String, dynamic> a) {
    who(a, adminOnly);
    final name = asStr(a['name']);
    if (name.isEmpty) throw OpError('Name is required');
    final sort = asInt(a['sort']);
    return db.tx<Map<String, dynamic>>(() {
      int id;
      if (a['id'] == null) {
        id = db.insert('INSERT INTO categories(name,sort) VALUES(?,?)', [name, sort]);
      } else {
        id = asInt(a['id']);
        db.x('UPDATE categories SET name=?, sort=? WHERE id=?', [name, sort, id]);
      }
      bump();
      return <String, dynamic>{'id': id};
    });
  }

  Map<String, dynamic> deleteCategory(Map<String, dynamic> a) {
    who(a, adminOnly);
    final id = asInt(a['id']);
    return db.tx<Map<String, dynamic>>(() {
      if (db.q('SELECT id FROM items WHERE category_id=? AND active=1', [id]).isNotEmpty) {
        throw OpError('Move or delete the items in this category first');
      }
      db.x('UPDATE categories SET active=0 WHERE id=?', [id]);
      bump();
      return <String, dynamic>{'ok': true};
    });
  }

  Map<String, dynamic> saveItem(Map<String, dynamic> a) {
    who(a, adminOnly);
    final name = asStr(a['name']);
    if (name.isEmpty) throw OpError('Name is required');
    final price = asInt(a['price'], -1);
    if (price < 0) throw OpError('Price is required');
    final cost = max(0, asInt(a['cost']));
    final cat = a['categoryId'] == null ? null : asInt(a['categoryId']);
    final sort = asInt(a['sort']);
    return db.tx<Map<String, dynamic>>(() {
      if (cat != null && db.q('SELECT id FROM categories WHERE id=? AND active=1', [cat]).isEmpty) {
        throw OpError('Category not found');
      }
      int id;
      if (a['id'] == null) {
        id = db.insert('INSERT INTO items(category_id,name,price,cost,sort) VALUES(?,?,?,?,?)',
            [cat, name, price, cost, sort]);
      } else {
        id = asInt(a['id']);
        db.x('UPDATE items SET category_id=?, name=?, price=?, cost=?, sort=? WHERE id=?',
            [cat, name, price, cost, sort, id]);
      }
      bump();
      return <String, dynamic>{'id': id};
    });
  }

  Map<String, dynamic> deleteItem(Map<String, dynamic> a) {
    who(a, adminOnly);
    db.tx(() {
      db.x('UPDATE items SET active=0 WHERE id=?', [asInt(a['id'])]);
      bump();
    });
    return {'ok': true};
  }

  Map<String, dynamic> saveTable(Map<String, dynamic> a) {
    who(a, adminOnly);
    final name = asStr(a['name']);
    if (name.isEmpty) throw OpError('Name is required');
    final area = asStr(a['area']);
    final seats = max(1, asInt(a['seats'], 4));
    final sort = asInt(a['sort']);
    return db.tx<Map<String, dynamic>>(() {
      final dup = db.q('SELECT id FROM dining_tables WHERE active=1 AND name=? AND id<>?', [name, asInt(a['id'], -1)]);
      if (dup.isNotEmpty) throw OpError('Table name already used');
      int id;
      if (a['id'] == null) {
        id = db.insert('INSERT INTO dining_tables(name,area,seats,sort) VALUES(?,?,?,?)', [name, area, seats, sort]);
      } else {
        id = asInt(a['id']);
        db.x('UPDATE dining_tables SET name=?, area=?, seats=?, sort=? WHERE id=?', [name, area, seats, sort, id]);
      }
      bump();
      return <String, dynamic>{'id': id};
    });
  }

  Map<String, dynamic> deleteTable(Map<String, dynamic> a) {
    who(a, adminOnly);
    final id = asInt(a['id']);
    return db.tx<Map<String, dynamic>>(() {
      if (db.q("SELECT id FROM orders WHERE table_id=? AND status='open'", [id]).isNotEmpty) {
        throw OpError('This table has an open order');
      }
      db.x('UPDATE dining_tables SET active=0 WHERE id=?', [id]);
      bump();
      return <String, dynamic>{'ok': true};
    });
  }

  void _keepAnAdmin(int id) {
    final isAdmin = db.q("SELECT id FROM staff WHERE id=? AND role='admin' AND active=1", [id]).isNotEmpty;
    final others = asInt(
        db.q("SELECT COUNT(*) AS n FROM staff WHERE active=1 AND role='admin' AND id<>?", [id]).first['n']);
    if (isAdmin && others == 0) throw OpError('Keep at least one admin');
  }

  Map<String, dynamic> saveStaff(Map<String, dynamic> a) {
    who(a, adminOnly);
    final id = a['id'] == null ? null : asInt(a['id']);
    final name = asStr(a['name']);
    if (name.isEmpty) throw OpError('Name is required');
    final role = asStr(a['role']);
    if (!roles.contains(role)) throw OpError('Invalid role');
    final pin = asStr(a['pin']);
    return db.tx<Map<String, dynamic>>(() {
      if (id == null && pin.isEmpty) throw OpError('PIN is required');
      String? hash;
      if (pin.isNotEmpty) {
        _checkPin(pin);
        hash = hashPin(pin);
        if (db.q('SELECT id FROM staff WHERE active=1 AND pin_hash=? AND id<>?', [hash, id ?? -1]).isNotEmpty) {
          throw OpError('This PIN is already used');
        }
      }
      if (id == null) {
        final nid = db.insert('INSERT INTO staff(name,role,pin_hash) VALUES(?,?,?)', [name, role, hash]);
        bump();
        return <String, dynamic>{'id': nid};
      }
      if (role != 'admin') _keepAnAdmin(id);
      db.x('UPDATE staff SET name=?, role=? WHERE id=?', [name, role, id]);
      if (hash != null) db.x('UPDATE staff SET pin_hash=? WHERE id=?', [hash, id]);
      bump();
      return <String, dynamic>{'id': id};
    });
  }

  Map<String, dynamic> deleteStaff(Map<String, dynamic> a) {
    final w = who(a, adminOnly);
    final id = asInt(a['id']);
    if (id == w['id']) throw OpError('You cannot remove yourself');
    return db.tx<Map<String, dynamic>>(() {
      _keepAnAdmin(id);
      db.x('UPDATE staff SET active=0 WHERE id=?', [id]);
      bump();
      return <String, dynamic>{'ok': true};
    });
  }

  dynamic call(String op, Map<String, dynamic> a) {
    switch (op) {
      case 'snapshot':
        return snapshot();
      case 'login':
        return login(a);
      case 'openOrder':
        return openOrder(a);
      case 'addLine':
        return addLine(a);
      case 'setLineQty':
        return setLineQty(a);
      case 'setLineNote':
        return setLineNote(a);
      case 'sendKitchen':
        return sendKitchen(a);
      case 'setGuests':
        return setGuests(a);
      case 'setDiscount':
        return setDiscount(a);
      case 'moveOrder':
        return moveOrder(a);
      case 'pay':
        return pay(a);
      case 'voidOrder':
        return voidOrder(a);
      case 'discardEmpty':
        return discardEmpty(a);
      case 'orderDetail':
        return orderDetail(a);
      case 'history':
        return history(a);
      case 'saveSettings':
        return saveSettings(a);
      case 'saveCategory':
        return saveCategory(a);
      case 'deleteCategory':
        return deleteCategory(a);
      case 'saveItem':
        return saveItem(a);
      case 'deleteItem':
        return deleteItem(a);
      case 'saveTable':
        return saveTable(a);
      case 'deleteTable':
        return deleteTable(a);
      case 'saveStaff':
        return saveStaff(a);
      case 'deleteStaff':
        return deleteStaff(a);
    }
    throw OpError('Unknown operation: $op');
  }
}
