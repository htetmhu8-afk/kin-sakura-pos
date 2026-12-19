import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/money.dart';
import '../data/ops.dart' show asInt, asStr, cashMethod;
import '../state/store.dart';
import 'theme.dart';
import 'widgets.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.orderId});
  final int orderId;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String _method = cashMethod;
  String _recv = '';
  bool _busy = false;
  Map<String, dynamic>? _done; // paid order (after success)
  Map<String, dynamic>? _last; // last seen open order
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _key(String k) {
    setState(() {
      if (k == 'del') {
        if (_recv.isNotEmpty) _recv = _recv.substring(0, _recv.length - 1);
      } else if (_recv.length < 9) {
        if (_recv.isEmpty && k.startsWith('0')) return;
        _recv += k;
      }
    });
  }

  KeyEventResult _onKey(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent || _method != cashMethod || _done != null) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      _key('del');
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter) {
      _pay();
      return KeyEventResult.handled;
    }
    final ch = e.character;
    if (ch != null && RegExp(r'^\d$').hasMatch(ch)) {
      _key(ch);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _pay() async {
    final o = _last;
    if (o == null || _busy || _done != null) return;
    final total = asInt(o['total']);
    final recv = _method == cashMethod ? asInt(_recv) : total;
    if (_method == cashMethod && recv < total) {
      toast(context, 'Received amount is less than the total', error: true);
      return;
    }
    setState(() => _busy = true);
    final r = await guard(context, () => StoreScope.read(context).run('pay', {
          'orderId': widget.orderId,
          'method': _method,
          'received': recv,
        }));
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r is Map) _done = r.cast<String, dynamic>();
    });
    if (_done?['printError'] != null) toast(context, _done!['printError'].toString(), error: true);
  }

  void _finish() => Navigator.of(context).popUntil((r) => r.isFirst);

  Future<void> _reprint() async {
    final r = await guard(context, () => StoreScope.read(context).run('reprint', {'orderId': widget.orderId}));
    if (r != null && mounted) toast(context, 'Printed');
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final live = s.openOrder(widget.orderId);
    if (live != null) _last = live;
    final o = _last;
    if (_done != null) return _success(_done!);
    if (o == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (live == null && !_busy) {
      // Closed on another device.
      return Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('This order was closed on another device', style: TextStyle(fontSize: 18)),
            const SizedBox(height: 16),
            PBtn('Back to tables', onTap: _finish),
          ]),
        ),
      );
    }

    final total = asInt(o['total']);
    final recv = asInt(_recv);
    final cash = _method == cashMethod;
    final change = recv - total;
    final accent = Theme.of(context).colorScheme.secondary;
    final lines = (o['lines'] as List).cast<Map<String, dynamic>>().where((l) => asInt(l['qty']) > 0).toList();
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 1100;
    final keyH = size.height < 700 ? 42.0 : 54.0;

    final summary = Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(o['table_name'] == null ? 'Takeaway #${o['no']}' : '${o['table_name']} · #${o['no']}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const Divider(height: 24),
          Expanded(
            child: ListView(
              children: [
                for (final l in lines)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(child: Text(asStr(l['name']), style: const TextStyle(height: 1.4))),
                      Text('×${l['qty']}', style: const TextStyle(color: C.muted)),
                      SizedBox(
                        width: 72,
                        child: Text(fmtKs(asInt(l['price']) * asInt(l['qty'])),
                            textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ]),
                  ),
              ],
            ),
          ),
          const Divider(height: 20),
          _kv('Subtotal', fmtKs(asInt(o['subtotal']))),
          if (asInt(o['discount']) > 0) _kv('Discount', '-${fmtKs(asInt(o['discount']))}'),
          if (asInt(o['service']) > 0) _kv('Service', fmtKs(asInt(o['service']))),
          if (asInt(o['tax']) > 0) _kv('Tax', fmtKs(asInt(o['tax']))),
        ],
      ),
    );

    final methods = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          color: C.dark,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Amount due', style: TextStyle(color: C.faint)),
            FittedBox(
              child: Text('${fmtKs(total)} Ks',
                  style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: GridView.count(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 3.2,
            children: [
              for (final m in s.methods)
                Material(
                  color: m == _method ? C.sel : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: m == _method ? C.dark : C.line, width: m == _method ? 2 : 1),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() => _method = m),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(children: [
                        Expanded(
                          child: Text(m, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                        ),
                        if (m == _method) const Icon(Icons.check),
                      ]),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    final cashPad = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cash) ...[
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Row(children: [
              const Text('Received', style: TextStyle(color: C.muted)),
              const Spacer(),
              Text(fmtKs(recv), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Row(children: [
              const Text('Change', style: TextStyle(color: C.muted)),
              const Spacer(),
              Text(recv >= total && recv > 0 ? '${fmtKs(change)} Ks' : '—',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.green)),
            ]),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final v in quickCash(total))
                ActionChip(
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  label: Text(v == total ? 'Exact' : fmtKs(v)),
                  onPressed: () => setState(() => _recv = '$v'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Keypad(onKey: _key, keyHeight: keyH),
        ] else
          Expanded(
            child: Panel(
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.qr_code_2, size: 96),
                  const SizedBox(height: 8),
                  Text(_method, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  Text('${fmtKs(total)} Ks', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
          ),
        if (cash) const Spacer(),
        const SizedBox(height: 12),
        SizedBox(
          height: 64,
          child: FilledButton.icon(
            onPressed: _busy || (cash && recv < total) ? null : _pay,
            icon: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check),
            label: const Text('Confirm payment'),
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: C.ink,
              disabledBackgroundColor: C.soft,
              textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Payment', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (wide) ...[SizedBox(width: 320, child: summary), const SizedBox(width: 18)],
              Expanded(child: methods),
              const SizedBox(width: 18),
              SizedBox(width: wide ? 380 : 340, child: cashPad),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kv(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(a, style: const TextStyle(color: C.muted))),
          Text(b, style: const TextStyle(color: C.muted)),
        ]),
      );

  Widget _success(Map<String, dynamic> d) {
    final cash = d['method'] == cashMethod;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Panel(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle, color: C.green, size: 64),
                const SizedBox(height: 12),
                Text('Paid · ${fmtKs(asInt(d['total']))} Ks',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                if (cash) ...[
                  const SizedBox(height: 16),
                  const Text('Change', style: TextStyle(color: C.muted)),
                  Text('${fmtKs(asInt(d['change_due']))} Ks',
                      style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: C.green)),
                ],
                const SizedBox(height: 24),
                Row(children: [
                  Expanded(child: PBtn('Reprint', kind: BtnKind.outline, icon: Icons.print_outlined, onTap: _reprint)),
                  const SizedBox(width: 12),
                  Expanded(child: PBtn('Done', kind: BtnKind.accent, onTap: _finish)),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
