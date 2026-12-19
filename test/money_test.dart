import 'package:cafe_pos/core/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fmtKs adds thousands separators', () {
    expect(fmtKs(0), '0');
    expect(fmtKs(999), '999');
    expect(fmtKs(1000), '1,000');
    expect(fmtKs(26400), '26,400');
    expect(fmtKs(1284000), '1,284,000');
    expect(fmtKs(-3600), '-3,600');
    expect(fmtKs(1499.6), '1,500');
  });

  test('totals: service and tax on subtotal minus discount', () {
    final t = calcTotals(subtotal: 24000, servicePct: 5, taxPct: 5);
    expect(t.service, 1200);
    expect(t.tax, 1200);
    expect(t.total, 26400);
  });

  test('totals: discount is clamped and never negative', () {
    expect(calcTotals(subtotal: 1000, discount: 5000).total, 0);
    expect(calcTotals(subtotal: 1000, discount: -50).discount, 0);
  });

  test('totals: takeaway without service, rounding', () {
    final t = calcTotals(subtotal: 3333, servicePct: 5, taxPct: 5, noService: true, roundTo: 50);
    expect(t.service, 0);
    expect(t.total % 50, 0);
  });

  test('quick cash buttons', () {
    expect(quickCash(26400).first, 26400);
    expect(quickCash(26400), contains(30000));
    expect(quickCash(5000), [5000, 10000, 50000]);
  });

  test('elapsed', () {
    expect(elapsed(0, 5 * 60000), '5m');
    expect(elapsed(0, 65 * 60000), '1h 05m');
    expect(elapsed(10, 0), '0m');
  });
}
