import 'dart:io';

import 'package:cafe_pos/data/backend.dart';
import 'package:cafe_pos/data/ops.dart';
import 'package:cafe_pos/net/api.dart';
import 'package:cafe_pos/net/server.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tablet <-> main device over real HTTP on localhost.
void main() {
  late Directory dir;
  late Backend backend;
  late PosServer server;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('pos_server');
    backend = await Backend.open(dir.path);
    backend.ops.setup(shopName: 'Srv', adminName: 'Boss', pin: '1234', sample: true);
    server = PosServer(backend);
    await server.start(port: 0);
  });

  tearDown(() async {
    await server.stop();
    backend.close();
    dir.deleteSync(recursive: true);
  });

  test('pairing, sync and an order from a tablet', () async {
    await expectLater(RemoteApi.pair('127.0.0.1', server.port, '000000x'), throwsA(isA<OpError>()));
    final key = await RemoteApi.pair('127.0.0.1', server.port, backend.ops.pairCode);
    expect(key, backend.ops.apiKey);

    final bad = RemoteApi('127.0.0.1', server.port, 'wrong');
    await expectLater(bad.rev(), throwsA(isA<OpError>()));
    bad.dispose();

    final api = RemoteApi('127.0.0.1', server.port, key);
    final snap = await api.snapshot();
    expect((snap['items'] as List), hasLength(12));

    final me = (await api.call('login', {'pin': '1234'})) as Map;
    final staffId = me['id'];
    final r0 = await api.rev();
    final o = (await api.call('openOrder', {'staffId': staffId})) as Map;
    final item = (snap['items'] as List).first as Map;
    await api.call('addLine', {'staffId': staffId, 'orderId': o['id'], 'itemId': item['id']});
    expect(await api.rev(), greaterThan(r0));

    // The main device sees the tablet's order immediately.
    expect(backend.ops.openOrders(), hasLength(1));

    // Errors come back as readable messages.
    await expectLater(
        api.call('pay', {'staffId': staffId, 'orderId': o['id'], 'method': 'Cash', 'received': 1}),
        throwsA(predicate((e) => e is OpError && e.message.contains('less than'))));

    // Restore is refused from a tablet.
    await expectLater(api.call('restore', {'staffId': staffId, 'name': 'x'}), throwsA(isA<OpError>()));
    api.dispose();
  });

  test('backup, rotation and restore on the main device', () async {
    final admin = asInt(backend.ops.login({'pin': '1234'})['id']);
    final first = backend.backupNow()['file'] as String;
    // Change data after the backup.
    backend.ops.saveItem({'staffId': admin, 'name': 'New', 'price': 100});
    expect((backend.ops.snapshot()['items'] as List), hasLength(13));
    final revBefore = backend.ops.rev;

    await backend.handle('restore', {'staffId': admin, 'name': first}, local: true);
    expect((backend.ops.snapshot()['items'] as List), hasLength(12));
    expect(backend.ops.rev, greaterThan(revBefore - 1));
    expect(backend.integrity, 'ok');
    // A safety backup was made before restoring.
    expect(backend.listBackups().length, greaterThanOrEqualTo(2));

    // Rotation keeps only the newest N.
    backend.ops.saveSettings({'staffId': admin, 'settings': {'keepBackups': 3}});
    for (var i = 0; i < 5; i++) {
      backend.backupNow();
      await Future<void>.delayed(const Duration(milliseconds: 1100));
    }
    expect(backend.listBackups().length, 3);
  });
}
