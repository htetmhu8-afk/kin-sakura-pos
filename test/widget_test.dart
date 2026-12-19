import 'dart:io';

import 'package:cafe_pos/data/db.dart';
import 'package:cafe_pos/data/ops.dart';
import 'package:cafe_pos/state/store.dart';
import 'package:cafe_pos/ui/admin/admin_screen.dart';
import 'package:cafe_pos/ui/app.dart';
import 'package:cafe_pos/ui/order_screen.dart';
import 'package:cafe_pos/ui/payment_screen.dart';
import 'package:cafe_pos/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Screen smoke tests at a 10" tablet size and a small 7–8" tablet size.
/// Any layout overflow makes these tests fail.
void main() {
  const sizes = [Size(1280, 800), Size(960, 600)];

  late Directory dir;
  late Db db;
  late Ops ops;
  late Store store;
  late int orderId;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('pos_ui');
    db = Db.memory();
    ops = Ops(db);
    ops.setup(shopName: 'UI Test', adminName: 'Boss', pin: '1234', sample: true);
    final me = ops.login({'pin': '1234'});
    final t = asInt(db.q("SELECT id FROM dining_tables WHERE name='T-05'").first['id']);
    orderId = asInt(ops.openOrder({'staffId': me['id'], 'tableId': t})['id']);
    for (final i in db.q('SELECT id FROM items LIMIT 6')) {
      ops.addLine({'staffId': me['id'], 'orderId': orderId, 'itemId': i['id'], 'note': 'note'});
    }
    store = Store(dir.path)
      ..cfg.mode = 'main'
      ..snap = ops.snapshot()
      ..me = me;
  });

  tearDown(() {
    db.close();
    dir.deleteSync(recursive: true);
  });

  Future<void> pump(WidgetTester tester, Size size, Widget child) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(StoreScope(
      store: store,
      child: MaterialApp(theme: buildTheme(store.accent), home: child),
    ));
    await tester.pump();
  }

  testWidgets('setup screen', (tester) async {
    final fresh = Store(Directory.systemTemp.createTempSync('pos_setup').path);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(PosApp(store: fresh));
    expect(find.text('Set up this device'), findsOneWidget);
    await tester.tap(find.text('Main device'));
    await tester.pump();
    expect(find.text('Admin PIN (4–6 digits)'), findsOneWidget);
  });

  for (final size in sizes) {
    final tag = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('login $tag', (tester) async {
      store.me = null;
      await pump(tester, size, const RootGate());
      expect(find.text('Enter PIN'), findsOneWidget);
    });

    testWidgets('tables $tag', (tester) async {
      await pump(tester, size, const RootGate());
      expect(find.text('T-05'), findsOneWidget);
      expect(find.text('T-01'), findsOneWidget);
    });

    testWidgets('order screen $tag', (tester) async {
      await pump(tester, size, OrderScreen(orderId: orderId));
      expect(find.text('T-05'), findsOneWidget);
      expect(find.text('Pay'), findsOneWidget);
    });

    testWidgets('payment screen $tag', (tester) async {
      await pump(tester, size, PaymentScreen(orderId: orderId));
      expect(find.text('Amount due'), findsOneWidget);
      await tester.tap(find.text('KBZPay'));
      await tester.pump();
      expect(find.text('Confirm payment'), findsOneWidget);
    });

    testWidgets('admin sections $tag', (tester) async {
      await pump(tester, size, const Scaffold(body: AdminScreen()));
      for (final label in ['Menu', 'Tables', 'Staff', 'Payments & tax', 'Printers', 'Devices', 'Backup', 'Shop']) {
        await tester.tap(find.widgetWithText(ListTile, label).first);
        await tester.pump();
        await tester.pump(const Duration(seconds: 5)); // let toasts finish
      }
    });
  }
}
