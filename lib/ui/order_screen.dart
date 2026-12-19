import 'package:flutter/material.dart';

import '../core/money.dart';
import '../data/ops.dart' show asInt, asNum, asStr;
import '../state/store.dart';
import 'payment_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key, required this.orderId});
  final int orderId;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  int _cat = 0;
  String _query = '';
  bool _leaving = false;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Store get _s => StoreScope.read(context);

  Future<void> _run(String op, Map<String, dynamic> args) async {
    await guard(context, () => _s.run(op, {'orderId': widget.orderId, ...args}));
  }

  void _discardIfEmpty() {
    final s = _s;
    s.run('discardEmpty', {'orderId': widget.orderId}).catchError((Object _) => null);
  }

  Future<void> _send() async {
    final r = await guard(context, () => _s.run('sendKitchen', {'orderId': widget.orderId}));
    if (r is Map && mounted) {
      if (r['printError'] != null) {
        toast(context, r['printError'].toString(), error: true);
      } else if ((r['ticket'] as List).isEmpty) {
        toast(context, 'Nothing new to send');
      } else {
        toast(context, 'Sent to kitchen');
      }
    }
  }

  Future<void> _note(Map<String, dynamic> line) async {
    final notes = ((_s.settings['quickNotes'] as List?) ?? const []).map((e) => e.toString()).toList();
    final c = TextEditingController(text: asStr(line['note']));
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(asStr(line['name'])),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: c, autofocus: true, decoration: const InputDecoration(labelText: 'Note')),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in notes)
                    ActionChip(
                      label: Text(n),
                      onPressed: () => c.text = c.text.isEmpty ? n : '${c.text}, $n',
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    c.dispose();
    if (r != null && mounted) await _run('setLineNote', {'lineId': line['id'], 'note': r});
  }

  Future<void> _more(String v, Map<String, dynamic> o) async {
    final s = _s;
    switch (v) {
      case 'move':
        {
          final busy = {for (final x in s.openOrders) x['table_id']};
          final free = s.tables.where((t) => !busy.contains(t['id'])).toList();
          final t = await showDialog<Map<String, dynamic>>(
            context: context,
            builder: (ctx) => SimpleDialog(
              title: const Text('Move to table'),
              children: [
                if (free.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('No free table')),
                for (final f in free)
                  SimpleDialogOption(
                    onPressed: () => Navigator.of(ctx).pop(f),
                    child: Padding(padding: const EdgeInsets.all(8), child: Text(asStr(f['name']))),
                  ),
              ],
            ),
          );
          if (t != null && mounted) await _run('moveOrder', {'tableId': t['id']});
        }
      case 'discount':
        {
          final r = await formDialog(context, 'Discount (Ks)',
              [FSpec('d', 'Amount', initial: '${asInt(o['discount'])}', kind: 'number')]);
          if (r != null && mounted) await _run('setDiscount', {'discount': asInt(r['d'])});
        }
      case 'bill':
        {
          final r = await guard(context, () => s.run('printBill', {'orderId': widget.orderId}));
          if (r != null && mounted) toast(context, 'Bill printed');
        }
      case 'void':
        {
          final r = await formDialog(context, 'Cancel whole order?', [const FSpec('reason', 'Reason')]);
          if (r == null || !mounted) return;
          _leaving = true;
          final ok =
              await guard(context, () => s.run('voidOrder', {'orderId': widget.orderId, 'reason': r['reason']}));
          if (!mounted) return;
          if (ok != null) {
            Navigator.of(context).pop();
          } else {
            _leaving = false;
          }
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final o = s.openOrder(widget.orderId);
    if (o == null) {
      // Paid, cancelled or removed on another device.
      if (!_leaving) {
        _leaving = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final route = ModalRoute.of(context);
          if (mounted && route != null && route.isCurrent) Navigator.of(context).pop();
        });
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final width = MediaQuery.sizeOf(context).width;
    final panelW = width < 1000 ? 330.0 : 400.0;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_leaving) _discardIfEmpty();
      },
      child: Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              Expanded(child: _menu(s, o)),
              SizedBox(width: panelW, child: _panel(s, o)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menu(Store s, Map<String, dynamic> o) {
    final cats = s.categories;
    final labels = ['All', for (final c in cats) asStr(c['name'])];
    if (_cat >= labels.length) _cat = 0;
    final q = _query.toLowerCase();
    final items = s.items.where((i) {
      if (_cat > 0 && i['category_id'] != cats[_cat - 1]['id']) return false;
      if (q.isNotEmpty && !asStr(i['name']).toLowerCase().contains(q)) return false;
      return true;
    }).toList();
    final inOrder = <int, int>{};
    for (final l in (o['lines'] as List).cast<Map<String, dynamic>>()) {
      final id = asInt(l['item_id']);
      inOrder[id] = (inOrder[id] ?? 0) + asInt(l['qty']);
    }
    final accent = Theme.of(context).colorScheme.secondary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Search',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() {
                              _search.clear();
                              _query = '';
                            }),
                          ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ChipBar(labels: labels, selected: _cat, onSelect: (i) => setState(() => _cat = i)),
          const SizedBox(height: 12),
          Expanded(
            child: items.isEmpty
                ? const Center(child: Text('No items', style: TextStyle(color: C.muted)))
                : GridView.builder(
                    padding: const EdgeInsets.only(bottom: 20),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 210,
                      mainAxisExtent: 116,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final it = items[i];
                      final n = inOrder[asInt(it['id'])] ?? 0;
                      return Material(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(color: n > 0 ? accent : C.line, width: n > 0 ? 2 : 1),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => _run('addLine', {'itemId': it['id']}),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(asStr(it['name']),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.4)),
                                const Spacer(),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text('${fmtKs(asInt(it['price']))} Ks',
                                          style: const TextStyle(color: C.muted, fontWeight: FontWeight.w600)),
                                    ),
                                    if (n > 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(10)),
                                        child: Text('$n', style: const TextStyle(fontWeight: FontWeight.w800)),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _panel(Store s, Map<String, dynamic> o) {
    final lines =
        (o['lines'] as List).cast<Map<String, dynamic>>().where((l) => asInt(l['qty']) > 0).toList();
    final unsent = (o['lines'] as List).cast<Map<String, dynamic>>().any((l) => asInt(l['qty']) != asInt(l['sent_qty']));
    final title = o['table_name'] == null ? 'Takeaway' : asStr(o['table_name']);
    final set = s.settings;

    Widget row(String a, String b, {bool big = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(a,
                    style: TextStyle(
                        color: big ? C.ink : C.muted, fontSize: big ? 16 : 14, fontWeight: big ? FontWeight.w600 : null)),
              ),
              Text(b,
                  style: TextStyle(
                      fontSize: big ? 26 : 14,
                      fontWeight: big ? FontWeight.w800 : FontWeight.w500,
                      color: big ? C.ink : C.muted)),
            ],
          ),
        );

    return Container(
      decoration: const BoxDecoration(color: Colors.white, border: Border(left: BorderSide(color: C.line))),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              ),
              Text('#${o['no']}', style: const TextStyle(color: C.muted)),
              PopupMenuButton<String>(
                tooltip: 'More',
                onSelected: (v) => _more(v, o),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'move', child: Text('Move table')),
                  const PopupMenuItem(value: 'bill', child: Text('Print bill')),
                  if (s.canPay) const PopupMenuItem(value: 'discount', child: Text('Discount')),
                  if (s.canPay) const PopupMenuItem(value: 'void', child: Text('Cancel order', style: TextStyle(color: C.red))),
                ],
              ),
            ],
          ),
          Row(
            children: [
              const Icon(Icons.person_outline, size: 18, color: C.muted),
              const SizedBox(width: 6),
              const Text('Guests', style: TextStyle(color: C.muted)),
              const Spacer(),
              QtyStepper(
                value: asInt(o['guests'], 1),
                min: 1,
                onChanged: (v) => _run('setGuests', {'guests': v}),
              ),
            ],
          ),
          const Divider(height: 24),
          Expanded(
            child: lines.isEmpty
                ? const Center(child: Text('Tap items to add', style: TextStyle(color: C.muted)))
                : ListView.separated(
                    itemCount: lines.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final l = lines[i];
                      final sent = asInt(l['sent_qty']) >= asInt(l['qty']) && asInt(l['sent_qty']) > 0;
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _note(l),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      if (sent) const Icon(Icons.check_circle, size: 14, color: C.green),
                                      if (sent) const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(asStr(l['name']),
                                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.4)),
                                      ),
                                    ]),
                                    if (asStr(l['note']).isNotEmpty)
                                      Text(asStr(l['note']), style: const TextStyle(fontSize: 13, color: C.amber)),
                                  ],
                                ),
                              ),
                              QtyStepper(
                                value: asInt(l['qty']),
                                onChanged: (v) => _run('setLineQty', {'lineId': l['id'], 'qty': v}),
                              ),
                              SizedBox(
                                width: 70,
                                child: Text(fmtKs(asInt(l['price']) * asInt(l['qty'])),
                                    textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          const Divider(height: 20),
          row('Subtotal', fmtKs(asInt(o['subtotal']))),
          if (asInt(o['discount']) > 0) row('Discount', '-${fmtKs(asInt(o['discount']))}'),
          if (asInt(o['service']) > 0) row('Service ${_pct(set['servicePct'])}', fmtKs(asInt(o['service']))),
          if (asInt(o['tax']) > 0) row('Tax ${_pct(set['taxPct'])}', fmtKs(asInt(o['tax']))),
          row('Total', '${fmtKs(asInt(o['total']))} Ks', big: true),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PBtn('Kitchen', icon: Icons.print_outlined, kind: BtnKind.outline, onTap: unsent ? _send : null),
              ),
              if (s.canPay) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: PBtn('Pay', kind: BtnKind.accent, onTap: lines.isEmpty
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => PaymentScreen(orderId: widget.orderId)))),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

String _pct(Object? v) {
  final n = asNum(v);
  return n == n.roundToDouble() ? '${n.round()}%' : '$n%';
}
