import 'dart:io';

import 'package:cafe_pos/data/db.dart';
import 'package:cafe_pos/data/ops.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Db db;
  late Ops ops;
  late int admin;

  int itemId(String name) => asInt(db.q('SELECT id FROM items WHERE name=?', [name]).first['id']);
  int tableId(String name) => asInt(db.q('SELECT id FROM dining_tables WHERE name=?', [name]).first['id']);

  setUp(() {
    db = Db.memory();
    ops = Ops(db);
    ops.setup(shopName: 'Test', adminName: 'Boss', pin: '1234', sample: true);
    admin = asInt(ops.login({'pin': '1234'})['id']);
  });

  tearDown(() => db.close());

  test('setup creates admin, sample data, keys', () {
    expect(ops.isSetUp, isTrue);
    expect(ops.snapshot()['items'], hasLength(12));
    expect(ops.snapshot()['tables'], hasLength(12));
    expect(ops.apiKey, hasLength(48));
    expect(ops.pairCode, hasLength(6));
    expect(Db.schemaVersion, db.raw.userVersion);
  });

  test('wrong PIN is rejected and locks after 5 tries', () {
    for (var i = 0; i < 5; i++) {
      expect(() => ops.login({'pin': '0000'}), throwsA(isA<OpError>()));
    }
    expect(() => ops.login({'pin': '1234'}), throwsA(predicate((e) => '$e'.contains('Too many'))));
  });

  test('full dine-in flow with kitchen deltas and cash payment', () {
    final rev0 = ops.rev;
    final id = asInt(ops.openOrder({'staffId': admin, 'tableId': tableId('T-05')})['id']);
    // Same table returns the same open order.
    expect(asInt(ops.openOrder({'staffId': admin, 'tableId': tableId('T-05')})['id']), id);
    expect(ops.rev, greaterThan(rev0));

    ops.addLine({'staffId': admin, 'orderId': id, 'itemId': itemId('မုန့်ဟင်းခါး')});
    ops.addLine({'staffId': admin, 'orderId': id, 'itemId': itemId('မုန့်ဟင်းခါး')});
    ops.addLine({'staffId': admin, 'orderId': id, 'itemId': itemId('ရှမ်းခေါက်ဆွဲ'), 'note': 'အစပ်လျှော့'});
    var o = ops.openOrders().firstWhere((x) => x['id'] == id);
    expect((o['lines'] as List), hasLength(2)); // merged
    expect(o['subtotal'], 11000);

    final k1 = ops.sendKitchen({'staffId': admin, 'orderId': id});
    expect((k1['ticket'] as List), hasLength(2));
    final k2 = ops.sendKitchen({'staffId': admin, 'orderId': id});
    expect((k2['ticket'] as List), isEmpty); // nothing new

    // Adding the same item after sending makes a new line.
    ops.addLine({'staffId': admin, 'orderId': id, 'itemId': itemId('မုန့်ဟင်းခါး')});
    o = ops.openOrders().firstWhere((x) => x['id'] == id);
    expect((o['lines'] as List), hasLength(3));
    final k3 = ops.sendKitchen({'staffId': admin, 'orderId': id});
    expect((k3['ticket'] as List).single['qty'], 1);

    // Cancel one sent item -> kitchen gets a negative line.
    final line = (o['lines'] as List).cast<Map<String, dynamic>>().last;
    ops.setLineQty({'staffId': admin, 'lineId': line['id'], 'qty': 0});
    final k4 = ops.sendKitchen({'staffId': admin, 'orderId': id});
    expect((k4['ticket'] as List).single['qty'], -1);

    o = ops.openOrders().firstWhere((x) => x['id'] == id);
    final total = asInt(o['total']);
    expect(total, 12100); // 11000 + 5% + 5%

    expect(() => ops.pay({'staffId': admin, 'orderId': id, 'method': 'Cash', 'received': total - 1}),
        throwsA(isA<OpError>()));
    final paid = ops.pay({'staffId': admin, 'orderId': id, 'method': 'Cash', 'received': 20000});
    expect(paid['status'], 'paid');
    expect(paid['change_due'], 20000 - total);
    expect(ops.openOrders(), isEmpty);
    expect(() => ops.addLine({'staffId': admin, 'orderId': id, 'itemId': itemId('ကော်ဖီ')}), throwsA(isA<OpError>()));

    final h = ops.history({'staffId': admin});
    expect(h['summary']['sales'], total);
    expect(h['summary']['count'], 1);
    expect(h['summary']['grossProfit'], 11000 - (1250 * 2 + 1500));
  });

  test('takeaway has no service charge by default', () {
    final id = asInt(ops.openOrder({'staffId': admin})['id']);
    ops.addLine({'staffId': admin, 'orderId': id, 'itemId': itemId('ကော်ဖီ'), 'qty': 2});
    final o = ops.openOrders().single;
    expect(o['type'], 'take');
    expect(o['service'], 0);
    expect(o['total'], 3150);
    final p = ops.pay({'staffId': admin, 'orderId': id, 'method': 'KBZPay'});
    expect(p['received'], 3150);
    expect(p['change_due'], 0);
  });

  test('roles: waiter cannot pay, discount or open admin', () {
    ops.saveStaff({'staffId': admin, 'name': 'Waiter', 'role': 'waiter', 'pin': '5555'});
    final w = asInt(ops.login({'pin': '5555'})['id']);
    final id = asInt(ops.openOrder({'staffId': w, 'tableId': tableId('T-01')})['id']);
    ops.addLine({'staffId': w, 'orderId': id, 'itemId': itemId('ကော်ဖီ')});
    ops.sendKitchen({'staffId': w, 'orderId': id});
    final line = (ops.openOrders().single['lines'] as List).single as Map<String, dynamic>;
    expect(() => ops.setLineQty({'staffId': w, 'lineId': line['id'], 'qty': 0}), throwsA(isA<OpError>()));
    expect(() => ops.pay({'staffId': w, 'orderId': id, 'method': 'Cash', 'received': 9999}), throwsA(isA<OpError>()));
    expect(() => ops.setDiscount({'staffId': w, 'orderId': id, 'discount': 100}), throwsA(isA<OpError>()));
    expect(() => ops.saveItem({'staffId': w, 'name': 'x', 'price': 1}), throwsA(isA<OpError>()));
    expect(() => ops.history({'staffId': w}), throwsA(isA<OpError>()));
  });

  test('staff rules: unique PIN, keep one admin, cannot remove self', () {
    expect(() => ops.saveStaff({'staffId': admin, 'name': 'B', 'role': 'cashier', 'pin': '1234'}),
        throwsA(predicate((e) => '$e'.contains('already used'))));
    expect(() => ops.saveStaff({'staffId': admin, 'name': 'B', 'role': 'cashier', 'pin': '12'}),
        throwsA(isA<OpError>()));
    expect(() => ops.saveStaff({'staffId': admin, 'id': admin, 'name': 'Boss', 'role': 'cashier'}),
        throwsA(predicate((e) => '$e'.contains('at least one admin'))));
    expect(() => ops.deleteStaff({'staffId': admin, 'id': admin}), throwsA(isA<OpError>()));
  });

  test('tables: busy table cannot be deleted or used as move target', () {
    final a = asInt(ops.openOrder({'staffId': admin, 'tableId': tableId('T-01')})['id']);
    final b = asInt(ops.openOrder({'staffId': admin, 'tableId': tableId('T-02')})['id']);
    expect(() => ops.deleteTable({'staffId': admin, 'id': tableId('T-01')}), throwsA(isA<OpError>()));
    expect(() => ops.moveOrder({'staffId': admin, 'orderId': b, 'tableId': tableId('T-01')}), throwsA(isA<OpError>()));
    ops.moveOrder({'staffId': admin, 'orderId': b, 'tableId': tableId('T-03')});
    expect(ops.openOrders().firstWhere((o) => o['id'] == b)['table_name'], 'T-03');
    expect(ops.discardEmpty({'staffId': admin, 'orderId': a})['removed'], isTrue);
  });

  test('settings are validated and Cash is always kept', () {
    final s = ops.saveSettings({
      'staffId': admin,
      'settings': {'servicePct': 500, 'methods': ['KBZPay', ''], 'roundTo': 7, 'unknown': 1, 'paperWidth': 58},
    });
    expect(s['servicePct'], 50);
    expect(s['methods'], ['Cash', 'KBZPay']);
    expect(s['roundTo'], 1);
    expect(s.containsKey('unknown'), isFalse);
    expect(s['paperWidth'], 58);
  });

  test('category with items cannot be deleted; deleted items leave the menu', () {
    final cat = asInt(db.q('SELECT category_id FROM items WHERE name=?', ['ကော်ဖီ']).first['category_id']);
    expect(() => ops.deleteCategory({'staffId': admin, 'id': cat}), throwsA(isA<OpError>()));
    ops.deleteItem({'staffId': admin, 'id': itemId('ကော်ဖီ')});
    expect((ops.snapshot()['items'] as List).any((i) => i['name'] == 'ကော်ဖီ'), isFalse);
  });

  test('backup with VACUUM INTO produces a valid database', () {
    final dir = Directory.systemTemp.createTempSync('pos_test');
    final file = '${dir.path}/b.db';
    db.backupTo(file);
    final copy = sqlite3.open(file);
    expect(copy.select('PRAGMA quick_check').first.values.first, 'ok');
    expect(copy.select('SELECT COUNT(*) AS n FROM items').first['n'], 12);
    copy.dispose();
    dir.deleteSync(recursive: true);
  });
}
