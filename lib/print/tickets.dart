import '../core/money.dart';
import '../data/ops.dart' show asInt, asStr, asNum, cashMethod;
import 'printer.dart';

List<PLine> _head(Map<String, dynamic> s) => [
      PLine(asStr(s['shopName']), size: 34, bold: true, center: true),
      if (asStr(s['address']).isNotEmpty) PLine(asStr(s['address']), size: 21, center: true),
      if (asStr(s['phone']).isNotEmpty) PLine(asStr(s['phone']), size: 21, center: true),
      const PLine.div(),
    ];

List<PLine> _items(Map<String, dynamic> o) {
  final out = <PLine>[];
  for (final l in (o['lines'] as List).cast<Map<String, dynamic>>()) {
    final q = asInt(l['qty']);
    if (q <= 0) continue;
    out.add(PLine('${l['name']}  ×$q', right: fmtKs(asInt(l['price']) * q)));
    if (asStr(l['note']).isNotEmpty) out.add(PLine('   ${l['note']}', size: 20));
  }
  return out;
}

List<PLine> _totals(Map<String, dynamic> o, Map<String, dynamic> s) => [
      PLine('Subtotal', right: fmtKs(asInt(o['subtotal']))),
      if (asInt(o['discount']) > 0) PLine('Discount', right: '-${fmtKs(asInt(o['discount']))}'),
      if (asInt(o['service']) > 0) PLine('Service ${_pct(s['servicePct'])}', right: fmtKs(asInt(o['service']))),
      if (asInt(o['tax']) > 0) PLine('Tax ${_pct(s['taxPct'])}', right: fmtKs(asInt(o['tax']))),
      PLine('Total', right: '${fmtKs(asInt(o['total']))} Ks', size: 30, bold: true),
    ];

String _pct(Object? v) {
  final n = asNum(v);
  return n == n.roundToDouble() ? '${n.round()}%' : '$n%';
}

String _where(Map<String, dynamic> o) => o['table_name'] == null ? 'Takeaway' : asStr(o['table_name']);

List<PLine> receiptLines(Map<String, dynamic> o, Map<String, dynamic> s, {bool copy = false}) => [
      ..._head(s),
      if (copy) const PLine('COPY', bold: true, center: true),
      PLine('#${o['no']} · ${_where(o)}', right: dateTime(asInt(o['paid_at'], DateTime.now().millisecondsSinceEpoch))),
      PLine(asStr(o['staff_name']), right: '${o['guests']} guest(s)', size: 21),
      const PLine.div(),
      ..._items(o),
      const PLine.div(),
      ..._totals(o, s),
      PLine(asStr(o['method']), right: fmtKs(asInt(o['received']))),
      if (o['method'] == cashMethod) PLine('Change', right: fmtKs(asInt(o['change_due']))),
      const PLine.div(),
      if (asStr(s['receiptFooter']).isNotEmpty) PLine(asStr(s['receiptFooter']), center: true),
    ];

/// Bill shown to the customer before paying.
List<PLine> billLines(Map<String, dynamic> o, Map<String, dynamic> s) => [
      ..._head(s),
      const PLine('BILL', bold: true, center: true, size: 28),
      PLine('#${o['no']} · ${_where(o)}', right: dateTime(DateTime.now().millisecondsSinceEpoch)),
      const PLine.div(),
      ..._items(o),
      const PLine.div(),
      ..._totals(o, s),
    ];

List<PLine> kitchenLines(Map<String, dynamic> h, List<Map<String, dynamic>> rows) => [
      PLine(asStr(h['table']), size: 44, bold: true, center: true),
      PLine('#${h['no']} · ${hhmm(asInt(h['at']))} · ${h['staff']}', size: 22, center: true),
      const PLine.div(),
      for (final r in rows) ...[
        PLine(asInt(r['qty']) < 0 ? 'CANCEL ${-asInt(r['qty'])} × ${r['name']}' : '${r['qty']} × ${r['name']}',
            size: 32, bold: true),
        if (asStr(r['note']).isNotEmpty) PLine('   ${r['note']}', size: 26),
      ],
      const PLine.div(),
    ];

List<PLine> testLines(Map<String, dynamic> s) => [
      ..._head(s),
      const PLine('Printer test OK', bold: true, center: true),
      const PLine('မြန်မာစာ စမ်းသပ်ခြင်း', center: true),
      PLine(dateTime(DateTime.now().millisecondsSinceEpoch), center: true, size: 21),
    ];
