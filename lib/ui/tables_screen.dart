import 'dart:async';

import 'package:flutter/material.dart';

import '../core/money.dart';
import '../data/ops.dart' show asInt, asStr;
import '../state/store.dart';
import 'order_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class TablesScreen extends StatefulWidget {
  const TablesScreen({super.key});

  @override
  State<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends State<TablesScreen> {
  int _area = 0;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _go(Map<String, dynamic> args) async {
    final s = StoreScope.read(context);
    final r = await guard(context, () => s.run('openOrder', args));
    if (r == null || !mounted) return;
    final id = asInt((r as Map)['id']);
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderScreen(orderId: id)));
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final tables = s.tables;
    final areas = <String>{for (final t in tables) asStr(t['area'])}..remove('');
    final labels = ['All', ...areas];
    if (_area >= labels.length) _area = 0;
    final shown = _area == 0 ? tables : tables.where((t) => t['area'] == labels[_area]).toList();
    final byTable = <int, Map<String, dynamic>>{};
    final takeaways = <Map<String, dynamic>>[];
    for (final o in s.openOrders) {
      if (o['table_id'] == null) {
        takeaways.add(o);
      } else {
        byTable[asInt(o['table_id'])] = o;
      }
    }
    final busy = shown.where((t) => byTable.containsKey(t['id'])).length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('Tables', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
              const SizedBox(width: 20),
              if (labels.length > 1)
                Expanded(child: ChipBar(labels: labels, selected: _area, onSelect: (i) => setState(() => _area = i)))
              else
                const Spacer(),
              const SizedBox(width: 16),
              Text('${shown.length - busy} free · $busy seated', style: const TextStyle(color: C.muted)),
              const SizedBox(width: 16),
              PBtn('Takeaway', icon: Icons.add, height: 48, onTap: () => _go({})),
            ],
          ),
          if (takeaways.isNotEmpty) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: takeaways.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final o = takeaways[i];
                  return ActionChip(
                    avatar: const Icon(Icons.shopping_bag_outlined, size: 18),
                    label: Text('#${o['no']} · ${fmtKs(asInt(o['total']))}'),
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => OrderScreen(orderId: asInt(o['id'])))),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 18),
          Expanded(
            child: shown.isEmpty
                ? const Center(child: Text('No tables yet · Admin › Tables', style: TextStyle(color: C.muted)))
                : GridView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 200,
                      mainAxisExtent: 150,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                    ),
                    itemCount: shown.length,
                    itemBuilder: (_, i) {
                      final t = shown[i];
                      return _TableCard(
                        table: t,
                        order: byTable[asInt(t['id'])],
                        onTap: () => _go({'tableId': t['id']}),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _TableCard extends StatelessWidget {
  const _TableCard({required this.table, required this.order, required this.onTap});

  final Map<String, dynamic> table;
  final Map<String, dynamic>? order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final accent = Theme.of(context).colorScheme.secondary;
    final busy = o != null;
    final unsent = o != null &&
        (o['lines'] as List).cast<Map<String, dynamic>>().any((l) => asInt(l['qty']) != asInt(l['sent_qty']));
    final fg = busy ? Colors.white : C.ink;
    final sub = busy ? C.faint : C.muted;
    return Material(
      color: busy ? C.dark : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: busy ? C.dark : C.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(asStr(table['name']),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: fg)),
                  ),
                  if (unsent)
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                    ),
                  const SizedBox(width: 6),
                  Icon(Icons.person_outline, size: 16, color: sub),
                  Text(o != null ? '${o['guests']}' : '${table['seats']}', style: TextStyle(color: sub, fontSize: 13)),
                ],
              ),
              const Spacer(),
              if (o == null)
                Text('Free', style: TextStyle(color: sub, fontSize: 13))
              else ...[
                Text(elapsed(asInt(o['created_at'])), style: TextStyle(color: sub, fontSize: 13)),
                const SizedBox(height: 2),
                Text('${fmtKs(asInt(o['total']))} Ks',
                    style: TextStyle(color: fg, fontSize: 19, fontWeight: FontWeight.w700)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
