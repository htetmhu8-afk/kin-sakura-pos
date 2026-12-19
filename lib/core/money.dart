/// Money is always stored as whole kyats (int). No floating point in the database.
String fmtKs(num value) {
  final n = value.round();
  final digits = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) b.write(',');
    b.write(digits[i]);
  }
  return n < 0 ? '-$b' : b.toString();
}

class Totals {
  const Totals({
    required this.subtotal,
    required this.discount,
    required this.service,
    required this.tax,
    required this.total,
  });

  final int subtotal;
  final int discount;
  final int service;
  final int tax;
  final int total;

  Map<String, int> toJson() => {
        'subtotal': subtotal,
        'discount': discount,
        'service': service,
        'tax': tax,
        'total': total,
      };
}

/// Service and tax are both taken on (subtotal - discount).
Totals calcTotals({
  required int subtotal,
  int discount = 0,
  double servicePct = 0,
  double taxPct = 0,
  int roundTo = 1,
  bool noService = false,
}) {
  final d = discount < 0 ? 0 : (discount > subtotal ? subtotal : discount);
  final base = subtotal - d;
  final service = noService ? 0 : (base * servicePct / 100).round();
  final tax = (base * taxPct / 100).round();
  var total = base + service + tax;
  if (roundTo > 1) total = (total / roundTo).round() * roundTo;
  return Totals(subtotal: subtotal, discount: d, service: service, tax: tax, total: total);
}

/// Quick cash buttons: exact amount, then the next round notes.
List<int> quickCash(int total) {
  final out = <int>{total};
  for (final step in const [1000, 5000, 10000, 50000]) {
    final v = ((total + step - 1) ~/ step) * step;
    if (v > 0) out.add(v);
  }
  final l = out.toList()..sort();
  return l.take(4).toList();
}

String two(int v) => v.toString().padLeft(2, '0');

String ymd(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

String hhmm(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${two(d.hour)}:${two(d.minute)}';
}

String dateTime(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

/// "8m", "1h 05m"
String elapsed(int fromMs, [int? nowMs]) {
  final mins = (((nowMs ?? DateTime.now().millisecondsSinceEpoch) - fromMs) / 60000).floor();
  final m = mins < 0 ? 0 : mins;
  if (m < 60) return '${m}m';
  return '${m ~/ 60}h ${two(m % 60)}m';
}
