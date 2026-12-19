import 'package:flutter/material.dart';

import '../core/money.dart';
import '../data/ops.dart' show asInt, asStr;
import '../state/store.dart';
import 'theme.dart';
import 'widgets.dart';

/// Today's closed orders: totals, payment split, reprint.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  DateTime _day = DateTime.now();
  Map<String, dynamic>? _data;
  bool _loading = false;
  int _seenRev = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rev = StoreScope.of(context).rev;
    if (rev != _seenRev) {
      _seenRev = rev;
      _load();
    }
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    final r = await guard(context, () => StoreScope.read(context).run('history', {'day': ymd(_day)}));
    _loading = false;
    if (!mounted) return;
    if (r is Map) setState(() => _data = r.cast<String, dynamic>());
  }

  void _shift(int days) {
    final d = DateTime(_day.year, _day.month, _day.day + days);
    if (d.isAfter(DateTime.now())) return;
    setState(() {
      _day = d;
      _data = null;
    });
    _load();
  }

  Future<void> _open(Map<String, dynamic> row) async {
    final s = StoreScope.read(context);
    final r = await guard(context, () => s.run('orderDetail', {'orderId': row['id']}));
    if (r is! Map || !mounted) return;
    final o = r.cast<String, dynamic>();
    final lines = (o['lines'] as List).cast<Map<String, dynamic>>().where((l) => asInt(l['qty']) > 0);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('#${o['no']} · ${o['table_name'] ?? 'Takeaway'}'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final l in lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Expanded(child: Text('${l['name']}  ×${l['qty']}')),
                    Text(fmtKs(asInt(l['price']) * asInt(l['qty']))),
                  ]),
                ),
              const Divider(),
              Row(children: [
                Expanded(child: Text(o['status'] == 'void' ? 'Cancelled · ${o['note']}' : asStr(o['method']))),
                Text('${fmtKs(asInt(o['total']))} Ks', style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                Text('Opened ${hhmm(asInt(o['created_at']))}', style: const TextStyle(color: C.muted)),
                const Spacer(),
                if (o['paid_at'] != null)
                  Text('Closed ${hhmm(asInt(o['paid_at']))}', style: const TextStyle(color: C.muted)),
              ]),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close')),
          if (o['status'] == 'paid')
            FilledButton.icon(
              icon: const Icon(Icons.print_outlined),
              label: const Text('Reprint'),
              onPressed: () async {
                final ok = await guard(ctx, () => s.run('reprint', {'orderId': o['id']}));
                if (ok != null && ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final d = _data;
    final sum = (d?['summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    final orders = ((d?['orders'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final byMethod = (sum['byMethod'] as Map?)?.cast<String, dynamic>() ?? const {};
    final sales = asInt(sum['sales']);
    final count = asInt(sum['count']);
    final isToday = ymd(_day) == ymd(DateTime.now());

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Text(isToday ? 'Today' : ymd(_day), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
            const Spacer(),
            IconButton.outlined(tooltip: 'Previous day', onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
            const SizedBox(width: 8),
            IconButton.outlined(
                tooltip: 'Next day', onPressed: isToday ? null : () => _shift(1), icon: const Icon(Icons.chevron_right)),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Stat('Sales', '${fmtKs(sales)} Ks')),
            const SizedBox(width: 12),
            Expanded(child: Stat('Orders', '$count')),
            const SizedBox(width: 12),
            Expanded(child: Stat('Avg bill', count == 0 ? '—' : fmtKs(sales / count))),
            const SizedBox(width: 12),
            if (s.isAdmin)
              Expanded(child: Stat('Gross profit', fmtKs(asInt(sum['grossProfit'])), dark: true))
            else
              Expanded(child: Stat('Cancelled', '${asInt(sum['voids'])}')),
          ]),
          const SizedBox(height: 16),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Panel(
                    padding: EdgeInsets.zero,
                    child: d == null
                        ? const Center(child: CircularProgressIndicator())
                        : orders.isEmpty
                            ? const Center(child: Text('No orders', style: TextStyle(color: C.muted)))
                            : ListView.separated(
                                itemCount: orders.length,
                                separatorBuilder: (_, __) => const Divider(height: 1),
                                itemBuilder: (_, i) {
                                  final o = orders[i];
                                  final voided = o['status'] == 'void';
                                  return ListTile(
                                    onTap: () => _open(o),
                                    title: Text('#${o['no']} · ${o['table_name'] ?? 'Takeaway'}',
                                        style: const TextStyle(fontWeight: FontWeight.w600)),
                                    subtitle: Text(
                                        '${hhmm(asInt(o['created_at']))} → ${hhmm(asInt(o['paid_at']))} · ${elapsed(asInt(o['created_at']), asInt(o['paid_at']))}'),
                                    trailing: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(voided ? 'Cancelled' : '${fmtKs(asInt(o['total']))} Ks',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w700, color: voided ? C.red : C.ink)),
                                        Text(voided ? '' : asStr(o['method']), style: const TextStyle(color: C.muted)),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
                ),
                const SizedBox(width: 16),
                SizedBox(
                  width: 320,
                  child: Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Payments', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 12),
                        if (byMethod.isEmpty) const Text('—', style: TextStyle(color: C.muted)),
                        for (final e in byMethod.entries) ...[
                          Row(children: [
                            Expanded(child: Text(e.key)),
                            Text(fmtKs(asInt(e.value)), style: const TextStyle(fontWeight: FontWeight.w700)),
                          ]),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: sales == 0 ? 0 : asInt(e.value) / sales,
                              minHeight: 6,
                              color: C.dark,
                              backgroundColor: C.soft,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (asInt(sum['discount']) > 0)
                          Text('Discounts ${fmtKs(asInt(sum['discount']))}', style: const TextStyle(color: C.muted)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
